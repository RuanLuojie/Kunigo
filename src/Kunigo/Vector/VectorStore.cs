using Microsoft.EntityFrameworkCore;
using Models.Vector;

namespace Kunigo.Vector;

/// <summary>向量唯一碰資料庫的型別</summary>
/// <remarks>讀 vector 庫的 vw_embedding_source（要轉成向量的每一列與它的原文），寫 embedding；來源庫和 vector 不同庫，通知要在 vector 庫發，背景服務才收得到。</remarks>
public class VectorStore(VectorDbContext db)
{
    #region 統一的查詢來源

    /// <summary>要轉成向量的每一列</summary>
    private IQueryable<vw_embedding_source> ValidRows => db.vw_embedding_sources;

    #endregion

    #region 專用查詢方法

    /// <summary>待轉的列：還沒有向量，或原文、模型和存著的不同</summary>
    /// <param name="model">站台現在的模型</param>
    public List<vw_embedding_source> QueryEmbeddingSourceList(string model) =>
        [.. ValidRows.Where(row => row.embedded_model != model || row.embedded_text != row.text)];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>embedding 唯一的寫入：編號指得到的列整列換成送來的值（建立時刻不動），編號是零的新增</summary>
    /// <remarks>寫入方法照資料表開；送來的列由 VectorService 從 vw_embedding_source 整列帶過來。</remarks>
    /// <param name="rows">要寫回去的每一列</param>
    public void InsertEmbeddingList(IReadOnlyList<embedding> rows)
    {
        var ids = rows.Select(row => row.id).ToList();
        var held = db.embeddings.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        foreach (var pair in held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)))
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        }

        // 編號是零的是新的
        db.embeddings.AddRange(rows.Where(row => row.id == 0));

        db.SaveChanges();
    }

    #endregion

    #region 通知

    /// <summary>叫醒背景補向量（VectorService 在 vector 庫聽 embedding_queued）：來源剛寫進新的列時呼叫，不用等下一輪的 60 秒</summary>
    public void NotifyEmbeddingQueued() =>
        db.Database.ExecuteSqlRaw("SELECT pg_notify('embedding_queued', '')");

    #endregion
}

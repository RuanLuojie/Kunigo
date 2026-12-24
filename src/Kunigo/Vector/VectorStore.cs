using Microsoft.EntityFrameworkCore;
using Models.Kunigo;

namespace Kunigo.Vector;

/// <summary>向量資料：讀 vw_embedding、寫 embedding</summary>
public class VectorStore(KunigoDbContext db)
{
    #region 專用查詢方法

    /// <summary>待轉列表：還沒有向量，或原文、模型變了的每一列</summary>
    public List<vw_embedding> QueryItems() =>
        [.. db.vw_embeddings.Where(row => row.type == "source")];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫向量：把轉好的向量存進 embedding</summary>
    public void InsertEmbeddingList(IReadOnlyList<embedding> rows)
    {
        db.embeddings.UpdateRange(rows);
        db.SaveChanges();
    }

    #endregion
}

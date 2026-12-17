using Microsoft.EntityFrameworkCore;
using Models.Event;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄資料存取：event_log</summary>
public class AuditStore(EventDbContext db)
{
    #region 基本 CRUD 操作

    /// <summary>event_log 唯一的寫入：編號指得到的列整列換成送來的值（建立時刻不動），編號是零的新增；寫入後由資料庫依 detection_rule 判定要不要擋、寄不寄安全信</summary>
    /// <remarks>寫入方法照資料表開；事件只會新增。</remarks>
    /// <param name="rows">要寫回去的每一列</param>
    /// <param name="cancellationToken">取消</param>
    public async Task InsertEventLogListAsync(IReadOnlyList<event_log> rows, CancellationToken cancellationToken)
    {
        var ids = rows.Select(row => row.id).ToList();
        var held = await db.event_logs.Where(row => ids.Contains(row.id)).ToListAsync(cancellationToken);

        // 指得到的列：送來的值蓋上去，建立時刻不動
        foreach (var pair in held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)))
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        }

        // 編號是零的是新的
        db.event_logs.AddRange(rows.Where(row => row.id == 0));

        await db.SaveChangesAsync(cancellationToken);
    }

    #endregion
}

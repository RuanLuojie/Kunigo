using Microsoft.EntityFrameworkCore;
using Kunigo.Extensions;
using Models.Shared;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄資料：寫 event_log</summary>
public class AuditStore(SharedDbContext db)
{
    #region 基本 CRUD 操作

    /// <summary>寫事件紀錄：把請求和例外整份交給資料庫記下（event_log.record）</summary>
    public void InsertEventLogList(IReadOnlyList<event_log> rows) =>
        rows.ToList().ForEach(row => db.Database.ExecuteSql($"SELECT event_log.record({row.FactsText()}::jsonb)"));

    #endregion
}

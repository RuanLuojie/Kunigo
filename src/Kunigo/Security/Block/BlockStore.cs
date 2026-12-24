using Microsoft.EntityFrameworkCore;
using Kunigo.Extensions;
using Models.Shared;

namespace Kunigo.Security.Block;

/// <summary>封鎖資料：問資料庫這次請求要不要擋</summary>
public class BlockStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>被擋的理由：這次請求在黑名單上或中了要擋的規則的每一個理由</summary>
    public List<string> QueryStoppedList(event_log visit) =>
        [.. db.Database.SqlQuery<string>($"SELECT reason AS \"Value\" FROM block_list.stopped({visit.FactsText()}::jsonb)")];

    #endregion
}

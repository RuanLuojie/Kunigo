using Microsoft.EntityFrameworkCore;
using Models.Access;

namespace Kunigo.Security.Grant;

/// <summary>授權資料存取：vw_grant，與能不能進網址（asset_registry.can_enter）</summary>
public class GrantStore(AccessDbContext db)
{
    #region 統一的查詢來源

    /// <summary>啟用中人員的授權列</summary>
    private IQueryable<vw_grant> ValidRows => db.vw_grants;

    #endregion

    #region 專用查詢方法

    /// <summary>單一帳號的授權列</summary>
    /// <param name="accountId">帳號編號；未登入為 0</param>
    public List<vw_grant> QueryGrantList(int accountId) =>
        [.. ValidRows
            .Where(row => row.account_id == accountId)];

    /// <summary>單一：這個人能不能進這個網址（資料庫判斷）</summary>
    /// <param name="accountId">帳號編號；未登入為 0</param>
    /// <param name="controller">控制器；不是控制器的動作是空的</param>
    /// <param name="action">動作</param>
    public bool QueryEntry(int accountId, string? controller, string? action) =>
        db.Database.SqlQuery<bool>($"SELECT asset_registry.can_enter({accountId}, {controller}, {action}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

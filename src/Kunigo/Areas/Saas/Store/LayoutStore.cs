using Models.Person;

namespace Kunigo.Areas.Saas.Store;

/// <summary>外框唯一碰資料庫的型別</summary>
/// <remarks>讀 vw_layout 一支；看得到哪幾列由它帶出的 account_id 決定，這裡直接比對登入的人。</remarks>
public class LayoutStore(PersonDbContext db)
{
    #region 統一的查詢來源

    /// <summary>登入的人讀得到的每一列：他自己的帳號列與他的每一個角色</summary>
    /// <param name="accountId">登入的帳號編號</param>
    private IQueryable<vw_layout> ValidRows(int accountId) =>
        db.vw_layouts.Where(row => row.account_id == accountId);

    #endregion

    #region 專用查詢方法

    /// <summary>列表：他的帳號列與每一個角色</summary>
    /// <param name="accountId">登入的帳號編號</param>
    public List<vw_layout> QueryItems(int accountId) =>
        [.. ValidRows(accountId)];

    #endregion
}

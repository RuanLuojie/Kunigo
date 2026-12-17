using Models.Access;

namespace Kunigo.Areas.Saas.Store;

/// <summary>我的裝置唯一碰資料庫的型別</summary>
/// <remarks>讀 vw_access 的 ticket 列，寫只新增 access_key 的事件列；通知信由資料庫在寫入時自己排。
/// 看得到哪幾列由 vw_access 帶出的 employee_no 決定，這裡直接比對登入的人。</remarks>
public class DevicesStore(AccessDbContext db)
{
    #region 統一的查詢來源

    /// <summary>登入的人讀得到的每一列：他自己的每一張票</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    private IQueryable<vw_access> ValidRows(string employeeNo) =>
        db.vw_accesses.Where(row => row.type == "ticket" && row.employee_no == employeeNo);

    #endregion

    #region 專用查詢方法

    /// <summary>單一：他的那一張票（不論走到哪一步）</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="code">那一張票的編號</param>
    public List<vw_access> QueryItem(string employeeNo, string code) =>
        [.. ValidRows(employeeNo).Where(row => row.code == code)];

    /// <summary>列表：他登入著的每一台，與等他核准的新裝置</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    public List<vw_access> QueryItems(string employeeNo) =>
        [.. ValidRows(employeeNo).Where(row => row.active == true || row.step == "pending")];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>access_key 唯一的寫入：新增事件列（核准、撤銷），不改舊的</summary>
    /// <param name="rows">要新增的每一列</param>
    public void InsertAccessKeyList(IReadOnlyList<access_key> rows)
    {
        db.access_keys.AddRange(rows);
        db.SaveChanges();
    }

    #endregion
}

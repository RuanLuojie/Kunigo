using Models.Access;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>我的裝置：核准新裝置、撤銷一台</summary>
/// <remarks>只照實寫一筆發生的事；數字對不對、那一台還算不算數由 vw_access 算。</remarks>
public class DevicesLogic(DevicesStore store)
{
    #region 我的裝置

    /// <summary>外框的我的裝置：他登入著的每一台、等他核准的新裝置，與網址指到的那一台</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="focus">網址指到的那一台（剛核准、剛撤銷或正要核准的）；沒有是空的</param>
    public DeviceList Devices(string employeeNo, string focus) =>
        new()
        {
            rows = store.QueryItems(employeeNo),
            focus = store.QueryItem(employeeNo, focus),
        };

    /// <summary>核准新裝置：寫一筆核准（選的數字、核准的這一張票）；核准成了，通知信由資料庫在寫入時自己排</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="ticket">這一次拿著的票的編號</param>
    /// <param name="code">要核准的那一台</param>
    /// <param name="number">選的數字</param>
    public void Approve(string employeeNo, string ticket, string code, short number)
    {
        // 他的、還在等核准的那一台
        var held = store.QueryItem(employeeNo, code).Where(row => row.step == "pending").ToList();
        store.InsertAccessKeyList([.. held.Select(row => new access_key
        {
            type = "approve",
            owner_no = employeeNo,
            target_code = row.code,
            approved_by = ticket,
            answer_number = number,
        })]);
    }

    /// <summary>撤銷一台，或拒絕等核准的那一台：寫一筆撤銷</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="code">那一台</param>
    public void Revoke(string employeeNo, string code) =>
        store.InsertAccessKeyList([.. store.QueryItem(employeeNo, code).Select(row => new access_key
        {
            type = "revoke",
            owner_no = employeeNo,
            target_code = row.code,
            revoked_by = "revoke",
        })]);

    #endregion

    #region 模型

    /// <summary>外框的我的裝置</summary>
    public class DeviceList
    {
        /// <summary>他登入著的每一台，與等他核准的新裝置</summary>
        public List<vw_access> rows { get; set; } = [];

        /// <summary>網址指到的那一台；沒有就是空的</summary>
        public List<vw_access> focus { get; set; } = [];
    }

    #endregion
}

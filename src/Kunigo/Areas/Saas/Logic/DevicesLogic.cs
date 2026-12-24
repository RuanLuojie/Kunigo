using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>我的裝置邏輯：讓人員管理自己登入著的裝置</summary>
public class DevicesLogic(AccessStore store)
{
    #region 我的裝置

    /// <summary>我的裝置：讓人員在外框看到登入著的每一台和等他核准的新裝置（device），和網址指到的那一台（my_ticket）</summary>
    public List<vw_access_key> Devices(string focus) =>
        [.. store.QueryItems("device", null), .. store.QueryItem("my_ticket", focus)];

    /// <summary>核准新裝置：讓人員選對數字後新裝置加入</summary>
    public PageData.Answer Approve(string employeeNo, string ticket, string code, short number)
    {
        store.InsertAccessKeyList([new access_key { type = "approve", owner_no = employeeNo, target_code = code, approved_by = ticket, answer_number = number }]);

        return PageData.Answer.Success("核准已送出", code);
    }

    /// <summary>撤銷裝置：讓人員撤銷一台，或拒絕等核准的那一台</summary>
    public PageData.Answer Revoke(string employeeNo, string code)
    {
        store.InsertAccessKeyList([new access_key { type = "revoke", owner_no = employeeNo, target_code = code, revoked_by = "revoke" }]);

        return PageData.Answer.Success("已撤銷這台裝置", code);
    }

    /// <summary>還有人在用：人員在這台裝置按、打字時不會被當成閒置登出</summary>
    public void Stay() =>
        store.KeepAlive();

    #endregion
}

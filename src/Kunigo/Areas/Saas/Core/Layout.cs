using System.Security.Claims;
using Models.Access;
using Models.Person;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Core;

/// <summary>登入後每一頁的外框（畫布 Main）要畫的：登入的是誰、他能用哪些功能、功能選單上哪幾項右邊有數字、他的裝置</summary>
/// <remarks>授權列沿用這一次請求網址過濾器已查過的那一份，不再查第二次。</remarks>
public class Layout(GrantService grant, LayoutStore store, DevicesService devices, WebMailService webMail, PmService pm)
{
    /// <summary>登入那一位的外框</summary>
    /// <param name="user">這一次請求登入的那一位</param>
    /// <param name="focus">網址指到的那一台裝置（剛核准、剛撤銷或正要核准的）；沒有是空的</param>
    public Shell LoadShell(ClaimsPrincipal user, string focus)
    {
        // 他有授權的目錄、他的帳號與角色、他的裝置
        var accountId = user.AccountId();
        var grants = GrantLogic.Navigation(grant.LoadGrantList(accountId));
        // 右邊有數字的項目，每一項的數字怎麼拿
        var counted = new Dictionary<string, Func<string>> { ["WebMail"] = webMail.LoadUnread, ["Pm"] = pm.LoadUnread };

        return new Shell
        {
            grants = grants,
            counts = grants.Select(row => string.Concat(row.controller)).Distinct().Where(counted.ContainsKey).ToDictionary(one => one, one => counted[one]()),
            layout = store.QueryItems(accountId),
            devices = devices.LoadDevices(string.Concat(user.EmployeeNo()), focus),
        };
    }

    #region 模型

    /// <summary>外框：他有授權的部門、群組、畫面，他的帳號、角色與裝置</summary>
    public class Shell
    {
        /// <summary>有授權的部門（module）、群組（group）、畫面（page），照目錄的順序</summary>
        public List<vw_grant> grants { get; set; } = [];

        /// <summary>功能選單上右邊有數字的項目：鍵是那一項的控制器，值是要寫的數字（WebMail 是收件匣幾封未讀，Pm 是有新訊息的案件有幾個），沒有是空字串</summary>
        public Dictionary<string, string> counts { get; set; } = [];

        /// <summary>他的帳號列（account：職稱、幾個角色）與每一個角色（role）</summary>
        public List<vw_layout> layout { get; set; } = [];

        /// <summary>我的裝置：他登入著的每一台、等他核准的新裝置，與網址指到的那一台</summary>
        public DevicesLogic.DeviceList devices { get; set; } = new();
    }

    #endregion
}

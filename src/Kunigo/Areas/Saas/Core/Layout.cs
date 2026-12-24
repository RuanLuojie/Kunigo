using Models.Shared;
using Kunigo.Areas.Saas.Service;
using Kunigo.Security.Door;

namespace Kunigo.Areas.Saas.Core;

/// <summary>外框：登入後每一頁要畫的登入的是誰、他可用功能、選單上的數字和他的裝置</summary>
public class Layout(LayoutService sev, DoorService door, DevicesService devices, WebMailService webMail, PmService pm)
{
    /// <summary>外框：登入那一位每一頁的功能選單、選單上的數字、帳號與裝置</summary>
    public Shell LoadShell(string focus)
    {
        var grants = sev.LoadMenu();
        var counted = new Dictionary<string, Func<string>> { ["WebMail"] = webMail.LoadUnread, ["Pm"] = pm.LoadUnread };

        return new Shell
        {
            grants = grants,
            counts = counted.Where(one => grants.Any(row => row.controller == one.Key)).ToDictionary(one => one.Key, one => one.Value()),
            layout = sev.LoadPeople(),
            idle_minutes = sev.LoadIdle(),
            undo_seconds = sev.LoadUndo(),
            devices = devices.LoadDevices(focus),
            address = door.LoadDue(),
        };
    }

    #region 模型

    /// <summary>外框：他有授權的部門、群組、畫面，他的帳號、角色與裝置</summary>
    public class Shell
    {
        /// <summary>功能選單：他有授權的部門（module）、群組（group）、畫面（page），照目錄的順序</summary>
        public List<vw_asset_registry> grants { get; set; } = [];

        /// <summary>功能選單上右邊有數字的項目：鍵是那一項的控制器，值是要寫的數字（WebMail 是收件匣幾封未讀，Pm 是有新訊息的案件有幾個），沒有是空字串</summary>
        public Dictionary<string, string> counts { get; set; } = [];

        /// <summary>他自己那一列（user）與他持有的每一個角色（role），照 self_order</summary>
        public List<vw_principal> layout { get; set; } = [];

        /// <summary>閒置登出時間：公司資料設定的分鐘數</summary>
        public int idle_minutes { get; set; }

        /// <summary>復原的時限：刪掉、停用之後幾秒內按得到「復原」</summary>
        public int undo_seconds { get; set; }

        /// <summary>我的裝置：他登入著的每一台、等他核准的新裝置（device），與網址指到的那一台（my_ticket）</summary>
        public List<vw_access_key> devices { get; set; } = [];

        /// <summary>要檢查的站台網址：管得到設定的人這一次登入還沒檢查過的；沒有要檢查的是空的</summary>
        public string? address { get; set; }
    }

    #endregion
}

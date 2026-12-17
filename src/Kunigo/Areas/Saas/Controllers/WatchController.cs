using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>監控台（管理）：現況（現在怎樣、哪裡要注意）和設定（接的外部服務）在同一頁</summary>
/// <remarks>頁面只有外框；現況整塊是一支部分視圖，打開時、換一種功能、換看多久、每 15 秒更新都由同一支畫；設定的每一塊是 SettingsController 的部分視圖。
/// 誰進得來由授權（Security/Grant）照功能目錄的「監控台」決定，看不看得到設定照它的「設定」那顆按鈕。</remarks>
public class WatchController(WatchService sev) : BaseController
{
    #region 監控台

    /// <summary>打開監控台</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>監控台的內容</summary>
    /// <param name="range">看多久</param>
    /// <param name="part">看哪一種功能</param>
    /// <param name="item">看哪一筆要注意的；沒有就是看這一種功能的全部</param>
    /// <param name="page">要注意的第幾頁，從 1 開始</param>
    [HttpGet]
    public IActionResult Board(string? range, string? part, string? item, int page = 1) =>
        PartialView("Partials/Index/_Board", sev.LoadBoard(AccountId, range, part, item, page));

    #endregion
}

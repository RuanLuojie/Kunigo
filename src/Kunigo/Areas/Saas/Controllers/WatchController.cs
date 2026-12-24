using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>監控台：現況（現在怎樣、哪裡要注意）和設定（接的外部服務）在同一頁</summary>
public class WatchController(WatchService sev) : BaseController
{
    #region 監控台

    /// <summary>開啟頁面：管理員一眼看到現在的狀況和注意事項</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢監控內容：管理員選的時間範圍、功能、那一筆和那一頁要看的數字和事件</summary>
    [HttpGet]
    public IActionResult Board([StringLength(10)] string? range, [StringLength(10)] string? part, [StringLength(64)] string? id, int page = 1)
    {
        var now = sev.LoadPart(range, part);
        ViewData["now"] = now;
        ViewData["events"] = sev.LoadEvents(now, page);

        return PartialView("Partials/Index/_Board", sev.LoadBoard(now, id));
    }

    #endregion
}

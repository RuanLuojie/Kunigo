using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>使用說明：讓人員看他可用功能怎麼操作</summary>
public class HelpController(HelpService sev) : BaseController
{
    /// <summary>開啟頁面：讓人員打開一篇文章</summary>
    [HttpGet]
    public IActionResult Index(string? id)
    {
        var rows = sev.LoadHelp(id);

        return id == null || rows.Any(one => one.type == "page") ? View(rows) : RedirectToAction(nameof(Index), new { id = (string?)null });
    }
}

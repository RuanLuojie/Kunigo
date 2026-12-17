using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>支援：有問題時找誰、Kunigo 的原始碼在哪裡</summary>
/// <remarks>從個人面板打開；不登記在功能目錄，登入了就進得來。</remarks>
public class SupportController(SupportService sev) : BaseController
{
    /// <summary>打開支援頁</summary>
    [HttpGet]
    public IActionResult Index() => View(sev.LoadPage());
}

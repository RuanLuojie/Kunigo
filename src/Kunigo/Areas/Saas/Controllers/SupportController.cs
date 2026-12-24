using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>支援：讓人員知道有問題時找誰</summary>
public class SupportController(SupportService sev) : BaseController
{
    /// <summary>開啟頁面：讓人員看到客服信箱、站台網址和原始碼位置</summary>
    [HttpGet]
    public IActionResult Index() => View(sev.LoadPage());
}

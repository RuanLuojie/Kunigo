using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>首頁：讓還沒有任何功能可用的人員有一頁可以停</summary>
public class HomeController : BaseController
{
    /// <summary>開啟頁面：告訴人員目前沒有可用功能</summary>
    [HttpGet]
    public IActionResult Index() => View();
}

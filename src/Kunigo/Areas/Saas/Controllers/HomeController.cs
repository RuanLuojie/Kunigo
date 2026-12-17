using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>首頁：選單裡一頁都沒有時，登入的人停在這裡</summary>
/// <remarks>不登記在功能目錄，登入了就進得來；沒登入由授權轉到登入頁。</remarks>
public class HomeController : BaseController
{
    /// <summary>打開只有外框的頁，寫目前沒有能用的功能</summary>
    [HttpGet]
    public IActionResult Index() => View();
}

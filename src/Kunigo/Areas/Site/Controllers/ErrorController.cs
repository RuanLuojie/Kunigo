using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Site.Core;

namespace Kunigo.Areas.Site.Controllers;

/// <summary>站台的錯誤頁 /error：任何一個區域的畫面或請求出錯時，站台都轉到這裡（Program.cs 的 UseExceptionHandler）</summary>
/// <remarks>出錯時還沒登入也要看得到，Program.cs 讓 /error 不經認人與授權；出錯的請求是什麼方法都轉到這一頁。</remarks>
public class ErrorController : BaseController
{
    /// <summary>錯誤頁：不論出了什麼錯都回 404，不讓來試的人分得出是哪一種錯；回首頁再由首頁轉到登入或第一個有授權的頁</summary>
    [Route("/error")]
    public IActionResult Index()
    {
        // 一律 404
        Response.StatusCode = StatusCodes.Status404NotFound;

        return View();
    }
}

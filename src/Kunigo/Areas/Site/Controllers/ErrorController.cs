using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Site.Core;

namespace Kunigo.Areas.Site.Controllers;

/// <summary>錯誤頁：打不開的頁都轉到這裡</summary>
public class ErrorController : BaseController
{
    /// <summary>開啟頁面：沒有權限的寫沒有權限，其他的都寫找不到，讓來試的人分不出是哪一種錯</summary>
    [IgnoreAntiforgeryToken]
    [Route("/error/{code:int?}")]
    public IActionResult Index(int code = StatusCodes.Status404NotFound)
    {
        Response.StatusCode = code == StatusCodes.Status403Forbidden ? code : StatusCodes.Status404NotFound;

        return View(Response.StatusCode);
    }
}

using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Site.Core;
using Kunigo.Security.Door;

namespace Kunigo.Areas.Site.Controllers;

/// <summary>站台網址：從別的網址打開的人看到要去哪裡，檢查網域有沒有接對</summary>
[AnyAddress]
public class AddressController(DoorService sev) : BaseController
{
    /// <summary>開啟頁面：讓從別的網址打開的人看到這個站台的網址，按了過去</summary>
    [HttpGet(AddressMiddleware.Page)]
    public IActionResult Index() =>
        sev.LoadAddress(Request.Host.Host).site is { } site ? View(model: site) : Redirect("/");

    /// <summary>檢查網域：瀏覽器從填的那個網址走到這裡，記下帶來的網域和認出來的訪客</summary>
    [HttpGet(AddressMiddleware.Walk)]
    public IActionResult Walk(string? code)
    {
        Response.Headers.AccessControlAllowOrigin = "*";
        sev.SaveHeard(code, Request.Host.Value!, HttpContext.Connection.RemoteIpAddress);

        return NoContent();
    }

    /// <summary>檢查網域前置請求：讓別的網址上的瀏覽器可以帶著假的訪客位址走過來</summary>
    [HttpOptions(AddressMiddleware.Walk)]
    public IActionResult Allow()
    {
        Response.Headers.AccessControlAllowOrigin = "*";
        Response.Headers.AccessControlAllowHeaders = "X-Forwarded-For";

        return NoContent();
    }
}

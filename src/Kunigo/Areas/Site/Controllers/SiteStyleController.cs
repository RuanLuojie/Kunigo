using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Service;
using Kunigo.Areas.Site.Core;
using Kunigo.Security.Door;

namespace Kunigo.Areas.Site.Controllers;

/// <summary>站台樣式：讓還沒登入的人、手機、分享網址的地方也拿得到標誌、背景和圖示</summary>
[AnyAddress]
public class SiteStyleController(SiteStyleService sev) : BaseController
{
    /// <summary>讀取圖片：讓瀏覽器拿到放上來的標誌、圖示、背景</summary>
    [HttpGet("/style/{code}")]
    public IActionResult Image(string code)
    {
        var image = sev.LoadImage(code);
        Response.Headers.CacheControl = image == null ? "no-store" : "public, max-age=31536000, immutable";
        Response.Headers.ContentSecurityPolicy = "default-src 'none'; img-src data:; style-src 'unsafe-inline'";

        return image == null ? NotFound() : File(image.content!, image.content_type!);
    }

    /// <summary>讀取手機桌面設定：讓手機知道桌面上寫什麼、用哪一張圖示</summary>
    [HttpGet("/site.webmanifest")]
    public IActionResult Manifest()
    {
        Response.Headers.CacheControl = "no-cache";

        return new JsonResult(sev.LoadManifest()) { ContentType = "application/manifest+json" };
    }
}

using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>信件範本：讓架站的人在畫面上設計 Kunigo 寄出的每一封信</summary>
public class MailTemplateController(MailTemplateService sev) : BaseController
{
    /// <summary>開啟頁面：給架站的人信件範本頁的外框</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢範本：給畫面每一種信、兩份整封信的樣子現在用的</summary>
    [HttpGet]
    public IActionResult Data() => Json(new { letters = sev.LoadRows("letter"), styles = sev.LoadRows("style") });

    /// <summary>預覽信件：讓還沒儲存的內容也看得到收信的人會看到的樣子</summary>
    [HttpPost]
    public IActionResult Screen([Bind("code,preview,heading,blocks,style")] message_template letter) =>
        Content(sev.LoadScreen(letter), "text/plain; charset=utf-8");

    /// <summary>讀取圖片：給畫面信上放的一張圖</summary>
    [HttpGet]
    public IActionResult Image(string code)
    {
        var image = sev.LoadImage(code);
        Response.Headers.CacheControl = "private, max-age=31536000, immutable";
        return image?.content == null ? NotFound() : File(image.content, image.content_type!);
    }

    /// <summary>查詢版本：給架站的人一種信和它的整封信存過的每一版</summary>
    [HttpGet]
    public IActionResult Versions(string code) =>
        PartialView("Partials/Index/_Versions", sev.LoadVersions(code));

    /// <summary>儲存範本：讓改過的每一封信和整封信的樣子一次存好，下一封信就照新的寄；沒有代碼、只有名稱的是新增一封</summary>
    [HttpPost]
    public IActionResult Save([Bind("code,name,title,preview,heading,blocks")] List<message_template> letters, [Bind("code,style")] List<message_template> styles) =>
        Json(sev.LoadSaved(letters, styles, EmployeeNo));

    /// <summary>上傳圖片：讓信裡放得進自己的圖</summary>
    [HttpPost]
    public async Task<IActionResult> Picture([Bind("width,height,tone")] message_template picture, IFormFile file, CancellationToken cancellationToken) =>
        Json(await sev.LoadPicture(picture, file, EmployeeNo, cancellationToken));

    /// <summary>寄送測試信：讓架站的人在自己的信箱裡看畫面上現在的樣子</summary>
    [HttpPost]
    public IActionResult Test([Bind("code,title,preview,heading,blocks,style")] message_template letter) =>
        Json(sev.LoadTested(letter, EmployeeNo, AccountId));
}

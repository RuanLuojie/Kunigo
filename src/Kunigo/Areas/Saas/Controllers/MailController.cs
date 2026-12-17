using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>信件（管理 › 信件與信箱）：IT 看 Kunigo 排進來的每一封信寄得怎樣，寄不出去的修好之後按一下就重寄</summary>
/// <remarks>這一頁照公版，只看不改：查詢區、資料表、右邊面板；資料一次只拿畫面上那一頁。誰進得來由授權（Security/Grant）照功能目錄和每個人的權限決定。</remarks>
public class MailController(MailService sev) : BaseController
{
    /// <summary>打開信件</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>一頁資料：照查詢區的條件、表頭的排序</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult List([FromBody] PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>一封信的內容：面板下面那一格放的那一份；回的是信本身。直接打開這個網址時，裡面的程式不跑，除了公司網站的圖不連到外面</summary>
    /// <param name="id">哪一封</param>
    [HttpGet]
    public IActionResult Body(string id)
    {
        Response.Headers.ContentSecurityPolicy = "sandbox; default-src 'none'; img-src data:; style-src 'unsafe-inline'";
        Response.Headers.CacheControl = "no-store";
        return Content(sev.LoadBody(id), "text/html; charset=utf-8");
    }

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一封、操作的人、主旨、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult Log([FromBody] PageData.LogFind find) =>
        Json(sev.LoadLog(find));

    /// <summary>對一封信做一件事：重寄</summary>
    /// <param name="input">哪一封、做什麼</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Act([FromBody] PageData.ActInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadActed(input, EmployeeNo, cancellationToken));
}

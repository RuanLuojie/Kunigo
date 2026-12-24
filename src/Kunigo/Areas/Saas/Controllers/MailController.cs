using Models.Shared;
using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>信件：讓 IT 看 Kunigo 排進來的每一封信寄得怎樣，寄不出去的修好後重寄</summary>
public class MailController(MailService sev) : BaseController
{
    /// <summary>開啟頁面：給 IT 信件頁的外框</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢清單：給 IT 照查詢條件和排序的一頁信</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢信件內容：讓 IT 在面板下面看這封信寄出去的樣子，信裡的程式不跑</summary>
    [HttpGet]
    public IActionResult Body(Guid id)
    {
        Response.Headers.ContentSecurityPolicy = "sandbox; default-src 'none'; img-src data:; style-src 'unsafe-inline'";
        Response.Headers.CacheControl = "no-store";
        return Content(sev.LoadBody(id), "text/html; charset=utf-8");
    }

    /// <summary>查詢異動紀錄：讓 IT 看誰在什麼時候重寄了哪一封</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>重新寄送：讓 IT 把被拒、不確定的信再排進去寄</summary>
    [HttpPost]
    public IActionResult Retry(Guid id) =>
        Json(sev.LoadRetried(id));
}

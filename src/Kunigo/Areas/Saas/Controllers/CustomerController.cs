using Microsoft.AspNetCore.Mvc;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>客戶：PM 註冊客戶和潛在客戶、替他開一張洽詢</summary>
public class CustomerController(CustomerService sev) : BaseController
{
    /// <summary>開啟頁面：PM 看每一個客戶和潛在客戶</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢清單：照查詢區的條件、表頭的排序</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢下拉選單：表單和查詢區要列的客戶來源</summary>
    [HttpGet]
    public IActionResult Options() =>
        Json(new { sources = sev.LoadSources() });

    /// <summary>查詢異動紀錄：PM 看誰在什麼時候註冊、修改、刪除了哪一個客戶</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>儲存：註冊、修改，或一次改很多筆</summary>
    [HttpPost]
    public IActionResult Save([Bind("id,name,source,want,budget,contact,phone,email,platform_no,note")] List<vw_pm> rows) =>
        Json(sev.LoadSaved(rows));

    /// <summary>儲存並新增案件：PM 註冊一個客戶，一次替他開一張洽詢</summary>
    [HttpPost]
    public IActionResult SaveOpen([Bind("name,source,want,budget,contact,phone,email,platform_no,note")] List<vw_pm> rows) =>
        Json(sev.LoadWelcomed(rows, EmployeeNo));

    /// <summary>新增案件：PM 替客戶在案件開一張洽詢</summary>
    [HttpPost]
    public IActionResult Open(int id) =>
        Json(sev.LoadOpened(id, EmployeeNo));

    /// <summary>刪除：PM 刪掉一個客戶</summary>
    [HttpPost]
    public IActionResult Delete(int id) =>
        Json(sev.LoadDeleted(id, EmployeeNo));

    /// <summary>復原刪除：PM 在 10 秒內收回剛才的刪除</summary>
    [HttpPost]
    public IActionResult Restore(int id) =>
        Json(sev.LoadRestored(id));
}

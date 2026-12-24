using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>註冊用信箱：管理員在子網域上開收信位址交給同事，拿去外面的網站註冊、收驗證信</summary>
public class TestMailController(TestMailService sev) : BaseController
{
    /// <summary>開啟頁面：管理員看每一個收信位址和使用人</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢下拉選單：管理員開信箱時可以選的使用人和網域</summary>
    [HttpGet]
    public async Task<IActionResult> Options(CancellationToken cancellationToken) =>
        Json(new { people = sev.LoadPeople(), zones = await sev.LoadZones(cancellationToken) });

    /// <summary>查詢清單：照查詢區的條件、表頭的排序</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢異動紀錄：管理員看誰在什麼時候新增、修改、刪除了哪一個信箱</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    [HttpPost]
    public IActionResult Save([Bind("id,local_part,sub,zone,note,employee_no")] List<vw_address> rows) =>
        Json(sev.LoadSaved(rows, EmployeeNo));

    /// <summary>刪除：管理員收回一個收信位址</summary>
    [HttpPost]
    public IActionResult Delete(Guid id) =>
        Json(sev.LoadDeleted(id, EmployeeNo));

    /// <summary>復原刪除：管理員在 10 秒內收回剛才的刪除</summary>
    [HttpPost]
    public IActionResult Restore(Guid id) =>
        Json(sev.LoadRestored(id));
}

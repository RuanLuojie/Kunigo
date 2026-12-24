using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>黑名單：還擋著的每一筆，手動新增、改到期時間、解除</summary>
public class BlockController(BanService sev) : BaseController
{
    /// <summary>開啟頁面：管理員看還擋著的每一筆，在這裡新增、改到期時間、解除</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢清單：照查詢區的條件、表頭的排序</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢異動紀錄：管理員看誰在什麼時候新增、修改、解除了哪一筆</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>儲存：新增、改到期時間，或一次改很多筆</summary>
    [HttpPost]
    public IActionResult Save([Bind("id,type,value,expires_wall")] List<vw_block_list> rows) =>
        Json(sev.LoadSaved(rows, EmployeeNo));

    /// <summary>解除：管理員放行一筆被擋的 IP、信箱或帳號</summary>
    [HttpPost]
    public IActionResult Lift(int id) =>
        Json(sev.LoadLifted(id, EmployeeNo));

    /// <summary>復原解除：管理員在 10 秒內收回剛才的解除</summary>
    [HttpPost]
    public IActionResult Restore(int id) =>
        Json(sev.LoadRestored(id, EmployeeNo));
}

using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>組織與人員：人員、角色、部門三頁，都照公版——查詢區、資料表、右邊面板裡的表單</summary>
public class OrgController(OrgService sev) : BaseController
{
    /// <summary>哪一頁：人員、角色、部門三頁送來的才收</summary>
    private sealed class PageAttribute : RequiredAttribute
    {
        /// <summary>不收時的字：沒有這一頁</summary>
        public PageAttribute() => ErrorMessage = "沒有這一頁";

        /// <summary>收不收：是三頁裡的一頁才收</summary>
        public override bool IsValid(object? value) => value is "people" or "roles" or "depts";
    }

    /// <summary>開啟人員頁面：管理員管理每一位人員</summary>
    public IActionResult People() =>
        Page("people");

    /// <summary>開啟角色頁面：管理員管理每一個角色和它可用功能</summary>
    public IActionResult Roles() =>
        Page("roles");

    /// <summary>開啟部門頁面：管理員管理部門的上下層和負責人</summary>
    public IActionResult Depts() =>
        Page("depts");

    /// <summary>一頁的外框：哪一頁，和停用、刪除這類按鈕有哪幾種</summary>
    private ViewResult Page(string kind)
    {
        ViewData["stops"] = sev.LoadStops();

        return View("Index", (object)kind);
    }

    /// <summary>查詢下拉選單：表單和查詢區要列的部門、角色、人員、功能</summary>
    public IActionResult Options() =>
        Json(new { principals = sev.LoadChoices(), assets = sev.LoadAssets() });

    /// <summary>查詢清單：照查詢區的條件、表頭的排序</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢異動紀錄：管理員看誰在什麼時候改了哪一位人員、角色或部門</summary>
    [HttpPost]
    public IActionResult Log([StringLength(20)] string kind, [Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(kind, find, skip, take));

    /// <summary>儲存：新增、修改，或一次改很多筆；was 是打開時看到的，清單只動改過的那幾筆</summary>
    [HttpPost]
    public IActionResult Save([Page] string kind, [Bind("id,name,english_name,forward_to,description,role_no,other_role_nos,org_no,manager_nos,asset_codes")] List<vw_principal> rows, [Bind("id,role_no,other_role_nos,org_no,manager_nos,asset_codes")] List<vw_principal> was) =>
        Json(sev.LoadSaved(kind, rows, was));

    /// <summary>儲存並辦好：管理員新增一位人員，一次辦好，發設定連結給本人</summary>
    [HttpPost]
    public IActionResult SaveReady([Page] string kind, [Bind("name,english_name,forward_to,role_no,other_role_nos")] List<vw_principal> rows) =>
        Json(sev.LoadHired(kind, rows));

    /// <summary>辦好人員：管理員把建立好的人員辦好，發設定連結給本人</summary>
    [HttpPost]
    public IActionResult Ready([Page] string kind, int id) =>
        Json(sev.LoadReady(kind, id));

    /// <summary>發送設定連結：管理員替辦好的人員再發一條設定連結</summary>
    [HttpPost]
    public IActionResult Join([Page] string kind, int id) =>
        Json(sev.LoadJoined(kind, id));

    /// <summary>更換密碼：管理員讓人員的舊密碼失效，發設定連結讓本人自己設新的</summary>
    [HttpPost]
    public IActionResult Password([Page] string kind, int id) =>
        Json(sev.LoadRenewed(kind, id));

    /// <summary>停用與刪除：管理員照選的那一種停用一位人員、角色或部門</summary>
    [HttpPost]
    public IActionResult Stop([Page] string kind, int id, string? stop, string? name) =>
        Json(sev.LoadStopped(kind, id, stop, name));

    /// <summary>復原停用與刪除：管理員收回剛才的停用、刪除</summary>
    [HttpPost]
    public IActionResult Restore([Page] string kind, int id) =>
        Json(sev.LoadRestored(kind, id));
}

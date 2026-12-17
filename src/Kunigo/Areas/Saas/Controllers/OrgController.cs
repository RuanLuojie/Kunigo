using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>組織與人員：人員、角色、部門三頁，都照公版——查詢區、資料表、右邊面板裡的表單</summary>
/// <remarks>三頁是同一張畫面，只差讀哪一種資料；資料一次只拿畫面上那一頁。</remarks>
public class OrgController(OrgService sev) : BaseController
{
    /// <summary>人員頁</summary>
    public IActionResult People() =>
        View("Index", (object)"people");

    /// <summary>角色頁</summary>
    public IActionResult Roles() =>
        View("Index", (object)"roles");

    /// <summary>部門頁</summary>
    public IActionResult Depts() =>
        View("Index", (object)"depts");

    /// <summary>下拉選單要列的部門、角色、人員、功能</summary>
    public IActionResult Options() =>
        Json(sev.LoadOptions(AccountId));

    /// <summary>一頁資料：照查詢區的條件、表頭的排序</summary>
    /// <param name="find">哪一頁、條件、排序、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult List([FromBody] OrgLogic.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一頁、哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult Log([FromBody] OrgLogic.LogFind find) =>
        Json(sev.LoadLog(find));

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    /// <param name="input">哪一頁、要寫的每一筆</param>
    [HttpPost]
    public IActionResult Save([FromBody] OrgLogic.SaveInput input) =>
        Json(sev.LoadSaved(input));

    /// <summary>對一筆做一件事：辦好、發設定連結、更換密碼、停用、刪除、復原</summary>
    /// <param name="input">哪一頁、哪一筆、做什麼</param>
    [HttpPost]
    public IActionResult Act([FromBody] OrgLogic.ActInput input) =>
        Json(sev.LoadActed(input));
}

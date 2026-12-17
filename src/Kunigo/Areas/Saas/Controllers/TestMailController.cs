using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>註冊用信箱（管理）：管理員在子網域上開收信位址交給同事，拿去外面的網站註冊、收驗證信</summary>
/// <remarks>這一頁照公版：查詢區、資料表、右邊面板裡的表單；資料一次只拿畫面上那一頁。誰進得來由授權（Security/Grant）照功能目錄和每個人的權限決定。</remarks>
public class TestMailController(TestMailService sev) : BaseController
{
    /// <summary>打開註冊用信箱</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>下拉選單要列的使用人、網域</summary>
    /// <param name="cancellationToken">請求取消</param>
    [HttpGet]
    public async Task<IActionResult> Options(CancellationToken cancellationToken) =>
        Json(await sev.LoadOptions(cancellationToken));

    /// <summary>一頁資料：照查詢區的條件、表頭的排序</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult List([FromBody] PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    [HttpPost]
    public IActionResult Log([FromBody] PageData.LogFind find) =>
        Json(sev.LoadLog(find));

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    /// <param name="input">要寫的每一筆</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Save([FromBody] TestMailLogic.SaveInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSaved(input, EmployeeNo, cancellationToken));

    /// <summary>對一筆做一件事：刪除、復原</summary>
    /// <param name="input">哪一筆、做什麼</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Act([FromBody] PageData.ActInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadActed(input, EmployeeNo, cancellationToken));
}

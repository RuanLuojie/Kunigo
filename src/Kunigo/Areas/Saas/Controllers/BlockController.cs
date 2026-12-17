using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Extensions;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>黑名單（管理）：還擋著的每一筆，手動新增、改到期時間、解除</summary>
/// <remarks>這一頁照公版：查詢區、資料表、右邊面板裡的表單；資料一次只拿畫面上那一頁。誰進得來由授權（Security/Grant）照功能目錄和每個人的權限決定。</remarks>
public class BlockController(BanService sev) : BaseController
{
    /// <summary>打開黑名單</summary>
    [HttpGet]
    public IActionResult Index() => View();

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

    /// <summary>儲存：新增、改到期時間，或一次改很多筆</summary>
    /// <param name="input">要寫的每一筆</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Save([FromBody] BanLogic.SaveInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSaved(input, HttpContext.Visit(), EmployeeNo, AccountId, cancellationToken));

    /// <summary>對一筆做一件事：解除、復原</summary>
    /// <param name="input">哪一筆、做什麼</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Act([FromBody] PageData.ActInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadActed(input, EmployeeNo, cancellationToken));
}

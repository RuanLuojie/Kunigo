using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>案件：PM 跟客戶確認、給樣品、給報價，跟開發的人來回；開發的人在這裡放樣品和 PLAN</summary>
/// <remarks>這一頁照公版：查詢區、資料表、右邊面板；面板下面一半是跟開發的對話、樣品、需求三個分頁，內容是站台畫好的一段。
/// 誰進得來由授權（Security/Grant）照功能目錄和每個人的權限決定。</remarks>
public class PmController(PmService sev) : BaseController
{
    /// <summary>打開案件</summary>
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

    /// <summary>對一張單做一件事：給客戶、客戶已確認、報價已給客戶、追進度、退回上一階段、取消這張單、停用和重新產生客戶的網址；每一個是功能目錄裡的一顆按鈕</summary>
    /// <param name="input">哪一張、做什麼</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Act([FromBody] PageData.ActInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadActed(input, EmployeeNo, cancellationToken));

    /// <summary>一個案件跟開發的對話：送來字或檔案就接成一則，回畫好的每一則</summary>
    /// <param name="input">哪一張單、說的話</param>
    /// <param name="file">這一則附的檔</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Chat([FromForm] PmLogic.ChatInput input, List<IFormFile> file, CancellationToken cancellationToken) =>
        PartialView("Partials/Index/_Chat", await sev.LoadChat(input, file, EmployeeNo, AccountId, cancellationToken));

    /// <summary>一個案件的樣品：送來檔案或網址就放上去，回畫好的每一個</summary>
    /// <param name="input">哪一張單、樣品的網址</param>
    /// <param name="file">放上來的檔</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Sample([FromForm] PmLogic.SampleInput input, List<IFormFile> file, CancellationToken cancellationToken) =>
        PartialView("Partials/Index/_Sample", await sev.LoadSample(input, file, EmployeeNo, Url.Action("Index", "Design", null, Request.Scheme)!, cancellationToken));

    /// <summary>一個案件的需求聊天框：送來一句話就找相關的需求，回畫好的每一次問答</summary>
    /// <param name="input">哪一張單、問的那一句</param>
    [HttpPost]
    public IActionResult Need([FromForm] PmLogic.NeedInput input) =>
        PartialView("Partials/Index/_Need", sev.LoadNeed(input, EmployeeNo));

    /// <summary>下載對話裡的一個檔，或一個樣品</summary>
    /// <param name="id">那個檔的編號</param>
    [HttpGet]
    public IActionResult File(string id) =>
        new[] { sev.LoadFile(id) }.Where(one => one != null).Select(one => (IActionResult)File(one!.content, one.type, one.name)).DefaultIfEmpty(NotFound()).First();
}

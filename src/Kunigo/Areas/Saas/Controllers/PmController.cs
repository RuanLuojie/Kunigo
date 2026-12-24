using Microsoft.AspNetCore.Mvc;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>案件：PM 跟客戶確認樣品、報價，跟開發來回；開發在這裡放樣品和 PLAN</summary>
public class PmController(PmService sev) : BaseController
{
    /// <summary>開啟頁面：PM、開發看手上的案件</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢清單：讓 PM 照查詢區的條件、表頭的排序看一頁案件</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢下拉選單：查詢區要列的案件階段</summary>
    [HttpGet]
    public IActionResult Options() =>
        Json(new { stages = sev.LoadStages() });

    /// <summary>查詢異動紀錄：讓 PM 看誰在什麼時候對案件做了什麼</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>提供客戶樣品：PM 讓客戶能用網址看樣品好了的那一版</summary>
    [HttpPost]
    public IActionResult Sample(int id) =>
        Json(sev.LoadGiven(id, EmployeeNo));

    /// <summary>登記客戶已確認：客戶在電話、LINE 說可以了，PM 替他記下確認</summary>
    [HttpPost]
    public IActionResult Agree(int id) =>
        Json(sev.LoadAgreed(id, EmployeeNo));

    /// <summary>提供客戶報價單：PM 讓客戶看得到還沒給的那一張報價單</summary>
    [HttpPost]
    public IActionResult Quote(int id) =>
        Json(sev.LoadQuoted(id, EmployeeNo));

    /// <summary>追進度：PM 在跟開發的對話裡問訂單做到哪裡</summary>
    [HttpPost]
    public IActionResult Chase(int id) =>
        Json(sev.LoadChased(id, EmployeeNo));

    /// <summary>退回上一階段：PM 把走錯一步的案件退回前一步</summary>
    [HttpPost]
    public IActionResult Back(int id) =>
        Json(sev.LoadBack(id, EmployeeNo));

    /// <summary>取消案件：PM 停掉這張單</summary>
    [HttpPost]
    public IActionResult Cancel(int id) =>
        Json(sev.LoadCancelled(id, EmployeeNo));

    /// <summary>復原退回與取消：PM 收回剛剛的退回、取消</summary>
    [HttpPost]
    public IActionResult Restore(int id) =>
        Json(sev.LoadRestored(id));

    /// <summary>停用客戶網址：PM 讓客戶的樣品網址打不開</summary>
    [HttpPost]
    public IActionResult Stop(int id) =>
        Json(sev.LoadStopped(id, EmployeeNo));

    /// <summary>重新產生客戶網址：PM 換一個新網址給客戶，舊的打不開</summary>
    [HttpPost]
    public IActionResult Renew(int id) =>
        Json(sev.LoadRenewed(id, EmployeeNo));

    /// <summary>查詢開發對話：PM、開發看一個案件來回說的每一則</summary>
    [HttpPost]
    public IActionResult Chat(int id)
    {
        var turns = sev.LoadChat(id, EmployeeNo, AccountId);
        ViewData["case"] = sev.LoadCase(id);
        ViewData["fresh"] = sev.LoadUnread();

        return PartialView("Partials/Index/_Chat", turns);
    }

    /// <summary>新增對話內容：PM、開發在案件的對話接一則，可以附檔</summary>
    [HttpPost]
    public async Task<IActionResult> Talk(int id, [Bind("body")] pm row, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadTalked(id, row, file, EmployeeNo, cancellationToken));

    /// <summary>查詢樣品：PM、開發看一個案件的每一版樣品和客戶的網址</summary>
    [HttpPost]
    public IActionResult Samples(int id)
    {
        ViewData["case"] = sev.LoadCase(id);
        ViewData["key"] = sev.LoadKey(id);

        return PartialView("Partials/Index/_Sample", sev.LoadSamples(id));
    }

    /// <summary>上傳樣品：開發放上一版樣品（檔案或網址）</summary>
    [HttpPost]
    public async Task<IActionResult> Put(int id, [Bind("body")] pm row, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadPut(id, row, file, EmployeeNo, cancellationToken));

    /// <summary>開啟需求問答：PM 看一個案件問過的每一次需求，知道現在能不能問</summary>
    [HttpPost]
    public IActionResult Need(int id)
    {
        ViewData["need"] = sev.LoadNeed(id);

        return PartialView("Partials/Index/_Need", sev.LoadAsks(id));
    }

    /// <summary>查詢需求：PM 拿客戶問的一句話，從需求裡找出相關的原文</summary>
    [HttpPost]
    public IActionResult Ask(int id, [Bind("body")] pm row) =>
        Json(sev.LoadAsked(id, row, EmployeeNo));

    /// <summary>查詢報價單：PM 看一個案件的每一張報價單，開新的、改還沒給客戶的</summary>
    [HttpPost]
    public IActionResult Quotes(int id)
    {
        ViewData["case"] = sev.LoadCase(id);
        ViewData["templates"] = sev.LoadTemplates();
        ViewData["fault"] = sev.LoadTemplateFault();

        return PartialView("Partials/Index/_Quote", sev.LoadQuotes(id));
    }

    /// <summary>儲存報價單：PM 開一張新的，或改還沒給客戶的那一張；was 是打開時看到的每一項</summary>
    [HttpPost]
    public IActionResult Sheet(int id, long sheet, [Bind("valid_until,template_id")] quotation row, List<PmLogic.Item> items, List<PmLogic.Item> was) =>
        Json(sev.LoadSheetSaved(id, sheet, row, items, was, EmployeeNo));

    /// <summary>刪除報價單：PM 拿掉還沒給客戶的那一張</summary>
    [HttpPost]
    public IActionResult Drop(int id, long sheet) =>
        Json(sev.LoadSheetDropped(id, sheet));

    /// <summary>下載合約：PM 拿到客戶送出申請後產生的 Word 檔</summary>
    [HttpGet]
    public IActionResult Contract(long sheet) =>
        sev.LoadContract(sheet) is { } one ? File(one.content!, ContractPaper.Kind, one.name) : NotFound();

    /// <summary>下載對話檔案：PM、開發拿到對話裡的檔或一版樣品</summary>
    [HttpGet]
    public IActionResult File(string id) =>
        sev.LoadFile(id) is { content: { } content } one ? File(content, one.content_type!, one.name) : NotFound();
}

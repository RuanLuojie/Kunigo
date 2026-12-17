using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>WebMail：公司人員在站台上收、寄自己公司信箱的信</summary>
/// <remarks>頁面只有外框，每一塊是一支部分視圖（Views/WebMail/Partials/Index）：打開時和之後換內容都跟這裡要同一支。
/// 每個人只看得到自己的信。誰進得來由授權（Security/Grant）照功能目錄和每個人的權限決定。</remarks>
public class WebMailController(WebMailService sev) : BaseController
{
    /// <summary>內文、簽名一格最多幾個位元組：圖是 data: 網址放在 html 裡（一張最多 1MB），表單一格預設只收 4MB，放寬到整個請求的上限（Kestrel 預設 30MB）</summary>
    private const int BodyMost = 30_000_000;

    /// <summary>打開 WebMail</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>左邊那一欄：自己的公司信箱、每一個信件匣、新增資料夾的輸入框</summary>
    /// <param name="box">現在看哪一個信件匣</param>
    /// <param name="shut">收起來的資料夾的編號，用空白隔開</param>
    [HttpGet]
    public IActionResult Boxes(string? box, string? shut) =>
        PartialView("Partials/Index/_Boxes", sev.LoadBoxes(box, shut, Mailbox));

    /// <summary>中間的清單：一個信件匣裡對得上搜尋和篩選的信</summary>
    /// <param name="input">哪一個信件匣、搜尋的字、篩選、排序、右邊正在看哪一封</param>
    [HttpGet]
    public IActionResult List(WebMailLogic.ListInput input) =>
        PartialView("Partials/Index/_List", sev.LoadList(input));

    /// <summary>右邊看一封信；收到的、還沒看過的變成已讀（剛對它做了事、重新畫時不變）</summary>
    /// <param name="id">哪一封；空的是還沒選</param>
    /// <param name="stay">1 是重新畫同一封</param>
    [HttpPost]
    public IActionResult Letter(string? id, string? stay) =>
        PartialView("Partials/Index/_Letter", sev.LoadLetter(id, stay, AccountId));

    /// <summary>右邊寫信的表單：打開一份草稿，或帶好一份新的（新寫、回覆、全部回覆、轉寄；第一次存時才寫進草稿匣）</summary>
    /// <param name="input">怎麼開、哪一份草稿或原信是哪一封</param>
    [HttpPost]
    public IActionResult Write(WebMailLogic.WriteInput input) =>
        PartialView("Partials/Index/_FormDataLetter", sev.LoadWrite(input, AccountId, Mailbox));

    /// <summary>一份草稿、一封信的附件那一列</summary>
    /// <param name="id">哪一份草稿、哪一封信</param>
    [HttpGet]
    public IActionResult Files(string? id) =>
        PartialView("Partials/Index/_Files", sev.LoadFiles(id));

    /// <summary>下載一個附件</summary>
    /// <param name="id">哪一個附件</param>
    [HttpGet]
    public IActionResult Download(string? id) =>
        new[] { sev.LoadFile(id) }.OfType<WebMailLogic.FileData>()
            .Select(file => (IActionResult)File(file.content, file.kind, file.name))
            .DefaultIfEmpty(NotFound()).First();

    /// <summary>存草稿：新開的表單第一次存時才開這份草稿，回草稿的編號</summary>
    /// <param name="input">哪一份草稿（新開的是空的）、怎麼開、原信、收件人、主旨、內文</param>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Save(WebMailLogic.SendInput input) =>
        Json(sev.LoadSaved(input, AccountId, Mailbox));

    /// <summary>寄出一份草稿</summary>
    /// <param name="input">哪一份草稿、收件人、主旨、內文</param>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Send(WebMailLogic.SendInput input) =>
        Json(sev.LoadSent(input, AccountId, Mailbox));

    /// <summary>捨棄一份草稿</summary>
    /// <param name="id">哪一份草稿</param>
    [HttpPost]
    public IActionResult Drop(string? id) =>
        Json(sev.LoadDropped(id));

    /// <summary>在草稿上加一個附件</summary>
    /// <param name="id">哪一份草稿</param>
    /// <param name="file">上傳的檔</param>
    [HttpPost]
    public IActionResult Attach(string? id, IFormFile file) =>
        Json(sev.LoadAttached(id, file, AccountId));

    /// <summary>從草稿拿掉一個附件</summary>
    /// <param name="id">哪一個附件</param>
    [HttpPost]
    public IActionResult Detach(string? id) =>
        Json(sev.LoadDetached(id));

    /// <summary>對一封信記一筆：標成已讀取、未讀取、旗標、分類</summary>
    /// <param name="input">哪一封、做什麼、哪一種分類</param>
    [HttpPost]
    public IActionResult Mark(WebMailLogic.MarkInput input) =>
        Json(sev.LoadMarked(input, AccountId));

    /// <summary>把一封信搬到一個信件匣（刪除、垃圾郵件、移動到、永久刪除）</summary>
    /// <param name="input">哪一封、搬到哪裡</param>
    [HttpPost]
    public IActionResult Move(WebMailLogic.MoveInput input) =>
        Json(sev.LoadMoved(input, AccountId));

    /// <summary>開一個資料夾、子資料夾，或改名</summary>
    /// <param name="input">哪一個資料夾、名稱、上一層資料夾</param>
    [HttpPost]
    public IActionResult Folder(WebMailLogic.FolderInput input) =>
        Json(sev.LoadFolder(input, AccountId));

    /// <summary>刪除一個自己開的資料夾</summary>
    /// <param name="id">哪一個資料夾</param>
    [HttpPost]
    public IActionResult Unfolder(string? id) =>
        Json(sev.LoadUnfolder(id));

    /// <summary>把一個信件匣裡的信全部標成已讀取</summary>
    /// <param name="box">哪一個信件匣</param>
    [HttpPost]
    public IActionResult ReadAll(string? box) =>
        Json(sev.LoadReadAll(box, AccountId));

    /// <summary>右邊的設定：簽名和規則；從一封收到的信的「用寄件者建立規則」打開的，停在規則、新增的表單帶好寄件者</summary>
    /// <param name="from">從哪一封信打開；空的是從齒輪打開</param>
    [HttpGet]
    public IActionResult Settings(string? from) =>
        PartialView("Partials/Index/_Settings", sev.LoadSettings(from));

    /// <summary>設定的規則那一塊：每一條規則和開著的表單（新增、編輯某一條，或收起來）</summary>
    /// <param name="open">表單開在哪裡：new 是新增，規則的編號是編輯那一條；空的是收起來</param>
    [HttpGet]
    public IActionResult Rules(string? open) =>
        PartialView("Partials/Index/_Rules", sev.LoadRules(open));

    /// <summary>規則表單上「同時套用到現在符合的 N 封信」的 N：照表單上現在填的條件算</summary>
    /// <param name="input">表單上的條件</param>
    [HttpPost]
    public IActionResult RuleCount(WebMailLogic.RuleInput input) =>
        Json(sev.LoadRuleCount(input));

    /// <summary>存簽名</summary>
    /// <param name="input">簽名（編輯框裡的 html）</param>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Signature(WebMailLogic.SignatureInput input) =>
        Json(sev.LoadSigned(input, AccountId));

    /// <summary>建立一條收信規則，或存一條規則的修改；勾了同時套用的，對現在符合的信做一次</summary>
    /// <param name="input">哪一條、每個條件、勾了的動作、要不要同時套用</param>
    [HttpPost]
    public IActionResult Rule(WebMailLogic.RuleInput input) =>
        Json(sev.LoadRuled(input, AccountId));

    /// <summary>刪除一條收信規則</summary>
    /// <param name="id">哪一條</param>
    [HttpPost]
    public IActionResult Unrule(string? id) =>
        Json(sev.LoadUnruled(id));
}

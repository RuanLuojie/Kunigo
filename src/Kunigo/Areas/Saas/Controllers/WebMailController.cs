using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>WebMail：讓公司人員在站台上收、寄自己公司信箱的信</summary>
public class WebMailController(WebMailService sev) : BaseController
{
    /// <summary>內文大小上限：讓內文、簽名放得下 data: 網址的圖，到整個請求的上限</summary>
    private const int BodyMost = 30_000_000;

    /// <summary>開啟頁面：給公司人員 WebMail 的外框</summary>
    [HttpGet]
    public IActionResult Index() => View(sev.LoadTags());

    /// <summary>查詢信件匣：給左邊那一欄自己的信箱、每一個信件匣和資料夾</summary>
    [HttpGet]
    public IActionResult Boxes(string? box, string? shut)
    {
        ViewData["mailbox"] = Mailbox;
        ViewData["now"] = sev.LoadBox(box);
        ViewData["shut"] = shut;

        return PartialView("Partials/Index/_Boxes", sev.LoadBoxes(shut));
    }

    /// <summary>查詢信件清單：給中間一個信件匣裡對得上搜尋和篩選的信</summary>
    [HttpGet]
    public IActionResult List([StringLength(40)] string? box, [StringLength(100)] string? find, [StringLength(20)] string? only, [StringLength(10)] string? scope, [StringLength(20)] string? sort,
        [StringLength(1)] string? desc, [StringLength(64)] string? at, int skip, int take, [StringLength(20)] string? part)
    {
        var found = sev.LoadList(box, find, only, scope, sort, desc, skip, take);
        ViewData["blank"] = sev.LoadBlank(found.total, box, find, only, scope);
        ViewData["scope"] = scope;
        ViewData["sort"] = sort;
        ViewData["at"] = at;
        ViewData["part"] = part;

        return PartialView("Partials/Index/_List", found);
    }

    /// <summary>開啟信件：給右邊一封信，收到沒看過的變成已讀</summary>
    [HttpPost]
    public IActionResult Letter(Guid? id, string? stay)
    {
        var letter = sev.LoadLetter(id, stay);
        ViewData["menu"] = sev.LoadMenu(letter?.id);
        ViewData["files"] = sev.LoadFiles(letter?.file_id);

        return PartialView("Partials/Index/_Letter", letter);
    }

    /// <summary>開啟寫信表單：給右邊寫信的表單，打開草稿或帶好新寫、回覆、全部回覆、轉寄的值</summary>
    [HttpPost]
    public IActionResult Write([StringLength(20)] string? kind, Guid? id)
    {
        var letter = sev.LoadWrite(kind, id);
        ViewData["kind"] = kind;
        ViewData["edit"] = true;
        ViewData["files"] = sev.LoadFiles(letter?.file_id);
        ViewData["people"] = sev.LoadPeople();

        return PartialView("Partials/Index/_FormDataLetter", letter);
    }

    /// <summary>查詢附件：給一份草稿、一封信的附件那一列</summary>
    [HttpGet]
    public IActionResult Files(Guid? id)
    {
        ViewData["edit"] = true;

        return PartialView("Partials/Index/_Files", sev.LoadFiles(id));
    }

    /// <summary>下載附件：讓公司人員把一個附件存到自己的電腦</summary>
    [HttpGet]
    public IActionResult Download(Guid? id) =>
        sev.LoadFile(id) is { } file ? File(Convert.FromBase64String(string.Concat(file.content)), string.Concat(file.content_type), file.subject) : NotFound();

    /// <summary>儲存草稿：讓寫到一半的信留在草稿</summary>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Save([Bind("id,mail_id,recipients,cc,bcc,subject,html")] mail letter, [StringLength(20)] string? kind, [StringLength(4000)] string? skip) =>
        Json(sev.LoadSaved(letter, kind, skip, AccountId, Mailbox));

    /// <summary>寄送信件：讓公司人員把一份草稿排進去寄</summary>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Send([Bind("id,recipients,cc,bcc,subject,html")] mail letter) =>
        Json(sev.LoadSent(letter, AccountId, Mailbox));

    /// <summary>捨棄草稿：讓公司人員把不要的草稿連附件一起刪掉</summary>
    [HttpPost]
    public IActionResult Drop(Guid id) =>
        Json(sev.LoadDropped(id));

    /// <summary>上傳附件：讓公司人員在草稿上加一個檔</summary>
    [HttpPost]
    public IActionResult Attach(Guid? id, IFormFile file) =>
        Json(sev.LoadAttached(id, file, AccountId));

    /// <summary>標記已讀取：讓公司人員把收到的信標成看過，一次一封或好幾封</summary>
    [HttpPost]
    public IActionResult Read(Guid[] id) =>
        Json(sev.LoadMarked(id, AccountId));

    /// <summary>標記未讀取：讓公司人員把一封收到的信標回沒看過</summary>
    [HttpPost]
    public IActionResult Unread(Guid? id) =>
        Json(sev.LoadUnmarked(id, AccountId));

    /// <summary>加上旗標：讓公司人員標出要再處理的信</summary>
    [HttpPost]
    public IActionResult Flag(Guid? id) =>
        Json(sev.LoadFlagged(id, AccountId));

    /// <summary>移除旗標：讓公司人員拿掉處理完的信的旗標</summary>
    [HttpPost]
    public IActionResult Unflag(Guid? id) =>
        Json(sev.LoadUnflagged(id, AccountId));

    /// <summary>加上分類：讓公司人員給一封信加上一種顏色分類</summary>
    [HttpPost]
    public IActionResult Tag(Guid? id, [StringLength(20)] string? value) =>
        Json(sev.LoadTagged(id, value, AccountId));

    /// <summary>移除分類：讓公司人員拿掉一封信的一種顏色分類</summary>
    [HttpPost]
    public IActionResult Untag(Guid? id, [StringLength(20)] string? value) =>
        Json(sev.LoadUntagged(id, value, AccountId));

    /// <summary>查詢可移動的信件匣：給勾了好幾封時的「移動到」，現在看的那一個不列</summary>
    [HttpGet]
    public IActionResult Places([StringLength(40)] string? box) =>
        PartialView("Partials/Index/_Places", sev.LoadPlaces(box));

    /// <summary>移動信件：讓公司人員把信搬到選的信件匣，一次一封或好幾封</summary>
    [HttpPost]
    public IActionResult Move(Guid[] id, [StringLength(40)] string? box) =>
        Json(sev.LoadMoved(id, box, AccountId));

    /// <summary>刪除信件：讓公司人員把信搬到刪除的郵件（id），已經在那裡的和草稿永久刪除（gone），一次一封或好幾封</summary>
    [HttpPost]
    public IActionResult Delete(Guid[] id, Guid[] gone) =>
        Json(sev.LoadDeleted(id, gone));

    /// <summary>標記垃圾郵件：讓公司人員把一封信搬到垃圾郵件</summary>
    [HttpPost]
    public IActionResult Junk(Guid? id) =>
        Json(sev.LoadJunked(id, AccountId));

    /// <summary>取消垃圾郵件：讓公司人員把一封信搬回收件匣</summary>
    [HttpPost]
    public IActionResult Unjunk(Guid? id) =>
        Json(sev.LoadUnjunked(id, AccountId));

    /// <summary>儲存資料夾：讓公司人員開資料夾、子資料夾，或改名</summary>
    [HttpPost]
    public IActionResult Folder([Bind("id,mail_id,subject")] mail folder) =>
        Json(sev.LoadFolder(folder, AccountId));

    /// <summary>刪除資料夾：讓公司人員刪掉自己開的資料夾</summary>
    [HttpPost]
    public IActionResult Unfolder(Guid id) =>
        Json(sev.LoadUnfolder(id));

    /// <summary>全部標記已讀取：讓公司人員把一個信件匣裡的信都標成看過</summary>
    [HttpPost]
    public IActionResult ReadAll(string? box) =>
        Json(sev.LoadReadAll(box));

    /// <summary>開啟設定：給右邊的簽名和收信規則，從一封信打開的帶好寄件者</summary>
    [HttpGet]
    public IActionResult Settings(Guid? from)
    {
        var rule = sev.LoadRuleFrom(from);
        ViewData["rules"] = sev.LoadRules();
        ViewData["open"] = rule == null ? string.Empty : "new";
        ViewData["rule"] = rule ?? new vw_mail();
        ViewData["count"] = sev.LoadTermCount(rule?.rule_terms);
        ViewData["menu"] = sev.LoadRuleMenu();
        ViewData["people"] = sev.LoadPeople();

        return PartialView("Partials/Index/_Settings", sev.LoadSignature());
    }

    /// <summary>查詢收信規則：給設定裡每一條收信規則和開著的表單</summary>
    [HttpGet]
    public IActionResult Rules(string? open)
    {
        var rule = sev.LoadRule(open);
        ViewData["open"] = open;
        ViewData["rule"] = rule;
        ViewData["count"] = sev.LoadTermCount(rule.rule_terms);
        ViewData["menu"] = sev.LoadRuleMenu();
        ViewData["people"] = sev.LoadPeople();

        return PartialView("Partials/Index/_Rules", sev.LoadRules());
    }

    /// <summary>計算規則符合封數：給規則表單上「同時套用到現在符合的 N 封信」的 N</summary>
    [HttpPost]
    public IActionResult RuleCount([Bind("when_sender,when_recipient,when_subject,when_body,when_without,when_attachment")] vw_mail rule) =>
        Json(sev.LoadRuleCount(rule));

    /// <summary>儲存簽名：讓公司人員寫信時自動接上自己的簽名</summary>
    [RequestFormLimits(ValueLengthLimit = BodyMost)]
    [HttpPost]
    public IActionResult Signature([Bind("html")] mail signature) =>
        Json(sev.LoadSigned(signature, AccountId));

    /// <summary>儲存收信規則：讓收到的信照公司人員定的條件自動整理</summary>
    [HttpPost]
    public IActionResult Rule([Bind("id,when_sender,when_recipient,when_subject,when_body,when_without,when_attachment,then_move,box,then_read,then_flag,then_tag,tag,then_delete")] vw_mail rule, bool now) =>
        Json(sev.LoadRuled(rule, now, AccountId));

    /// <summary>刪除收信規則：讓公司人員拿掉不要的收信規則</summary>
    [HttpPost]
    public IActionResult Unrule(Guid id) =>
        Json(sev.LoadUnruled(id));
}

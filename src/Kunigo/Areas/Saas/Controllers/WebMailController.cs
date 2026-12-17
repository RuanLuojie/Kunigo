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
    /// <summary>打開 WebMail</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>左邊那一欄：自己的公司信箱、每一個信件匣、新增資料夾的輸入框</summary>
    /// <param name="box">現在看哪一個信件匣</param>
    [HttpGet]
    public IActionResult Boxes(string? box) =>
        PartialView("Partials/Index/_Boxes", sev.LoadBoxes(box, Mailbox));

    /// <summary>中間的清單：一個信件匣裡對得上搜尋和篩選的信</summary>
    /// <param name="input">哪一個信件匣、搜尋的字、篩選、排序、右邊正在看哪一封</param>
    [HttpGet]
    public IActionResult List(WebMailLogic.ListInput input) =>
        PartialView("Partials/Index/_List", sev.LoadList(input));

    /// <summary>右邊看一封信；收到的、還沒看過的變成已讀</summary>
    /// <param name="id">哪一封；空的是還沒選</param>
    [HttpPost]
    public IActionResult Letter(string? id) =>
        PartialView("Partials/Index/_Letter", sev.LoadLetter(id, AccountId));

    /// <summary>右邊寫信的表單：打開一份草稿，或開一份新的（新寫、回覆、全部回覆、轉寄）</summary>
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

    /// <summary>存草稿</summary>
    /// <param name="input">哪一份草稿、收件人、主旨、內文</param>
    [HttpPost]
    public IActionResult Save(WebMailLogic.SendInput input) =>
        Json(sev.LoadSaved(input, AccountId, Mailbox));

    /// <summary>寄出一份草稿</summary>
    /// <param name="input">哪一份草稿、收件人、主旨、內文</param>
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

    /// <summary>對一封信記一筆：標成未讀取、旗標、分類</summary>
    /// <param name="input">哪一封、做什麼、哪一種分類</param>
    [HttpPost]
    public IActionResult Mark(WebMailLogic.MarkInput input) =>
        Json(sev.LoadMarked(input, AccountId));

    /// <summary>把一封信搬到一個信件匣（刪除、垃圾郵件、移動到、永久刪除）</summary>
    /// <param name="input">哪一封、搬到哪裡</param>
    [HttpPost]
    public IActionResult Move(WebMailLogic.MoveInput input) =>
        Json(sev.LoadMoved(input, AccountId));

    /// <summary>開一個資料夾，或改名</summary>
    /// <param name="input">哪一個資料夾、名稱</param>
    [HttpPost]
    public IActionResult Folder(WebMailLogic.FolderInput input) =>
        Json(sev.LoadFolder(input, AccountId));

    /// <summary>刪除一個自己開的資料夾</summary>
    /// <param name="id">哪一個資料夾</param>
    [HttpPost]
    public IActionResult Unfolder(string? id) =>
        Json(sev.LoadUnfolder(id));
}

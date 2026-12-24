using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Models.Kunigo;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>通訊：讓人員跟同事傳訊息，跟自己的對話當備忘錄</summary>
public class MessengerController(MessengerService sev, IHostApplicationLifetime life) : BaseController
{
    /// <summary>開啟頁面：給人員通訊的外框，清單、對話、工具欄打開後各自來拿</summary>
    [HttpGet]
    public IActionResult Index()
    {
        ViewData["keyed"] = sev.LoadKeyed();
        
        return View(sev.LoadPage(AccountId));
    }

    /// <summary>查詢對話清單：讓人員找對話、換顯示的種類</summary>
    [HttpGet]
    public IActionResult Rooms([StringLength(200)] string? find, string? now, string kind = "all")
    {
        ViewData["find"] = find;
        ViewData["now"] = now;
        
        return PartialView("Partials/Index/_Rooms", sev.LoadRooms(find, kind, now));
    }

    /// <summary>查詢對話內容：讓人員看一個對話，往上捲看更早的</summary>
    [HttpGet]
    public IActionResult Talk(string? room, long? seek, int count = 100)
    {
        ViewData["room"] = sev.LoadRoom(room);
        
        return PartialView("Partials/Index/_Talk", sev.LoadTalk(room, count, seek));
    }

    /// <summary>查詢釘選訊息：讓人員回頭找這個對話釘選的訊息</summary>
    [HttpGet]
    public IActionResult Pins(string? room) =>
        PartialView("Partials/Index/_Pins", sev.LoadPins(room));

    /// <summary>查詢文件：讓人員找這個對話傳過的圖片和文件</summary>
    [HttpGet]
    public IActionResult Files(string? room, [StringLength(200)] string? find, string? shelf)
    {
        ViewData["find"] = find;
        ViewData["shelf"] = shelf;
        
        return PartialView("Partials/Index/_Files", sev.LoadFiles(room, find, shelf));
    }

    /// <summary>查詢傳送對象：讓人員在轉發、新訊息時找要傳給誰</summary>
    [HttpGet]
    public IActionResult Targets([StringLength(200)] string? find, bool people, List<int> chosen)
    {
        ViewData["find"] = find;
        ViewData["people"] = people;
        ViewData["chosen"] = chosen;
        
        return PartialView("Partials/Index/_Targets", sev.LoadTargets(find, people));
    }

    /// <summary>查詢對話版本：讓畫面沒收到即時更新時比對哪幾個對話要重畫</summary>
    [HttpGet]
    public IActionResult Marks() => Json(sev.LoadMarks());

    /// <summary>接收即時更新：別人傳、改、刪、釘選時，把有變動的對話推給開著通訊的畫面</summary>
    [HttpGet]
    public async Task Stream()
    {
        using var stop = CancellationTokenSource.CreateLinkedTokenSource(HttpContext.RequestAborted, life.ApplicationStopping);
        Response.ContentType = "text/event-stream";
        Response.Headers.CacheControl = "no-cache";
        Response.Headers["X-Accel-Buffering"] = "no";

        try
        {
            await foreach (var piece in sev.LoadChanges(AccountId, stop.Token))
            {
                await Response.WriteAsync(piece, stop.Token);
                await Response.Body.FlushAsync(stop.Token);
            }
        }
        catch (OperationCanceledException)
        {
        }
    }

    /// <summary>讀取附件：讓人員看圖片、下載文件</summary>
    [HttpGet]
    public IActionResult Attachment(long id, string? save) =>
        sev.LoadFile(id) is { content: { } content } row ? File(content, row.content_type!, save == "1" ? row.title : null) : NotFound();

    /// <summary>讀取收到的帳密：讓人員按了複製時才拿到帳號和密碼</summary>
    [HttpGet]
    public IActionResult Secret(long id) => Json(sev.LoadSecret(id));

    /// <summary>讀取保險箱：把登入那一位加密的保險箱交給他的瀏覽器解開</summary>
    [HttpGet]
    public IActionResult Vault() => Json(sev.LoadVault());

    /// <summary>傳送文字：讓人員把話傳給對方</summary>
    [HttpPost]
    public IActionResult Send([Bind("text,reply_id")] message row, string? room) => Json(sev.LoadSent(row, room, AccountId));

    /// <summary>傳送檔案：讓人員把檔案傳給對方</summary>
    [HttpPost]
    public IActionResult Attach([Bind("width,height,reply_id")] message row, string? room, IFormFile? file) => Json(sev.LoadAttached(row, room, file, AccountId));

    /// <summary>傳送帳密：讓人員把保險箱裡的一組帳密交給對方</summary>
    [HttpPost]
    public IActionResult Card([Bind("name,text,secret_plain")] message row, string? room) => Json(sev.LoadCarded(row, room, AccountId));

    /// <summary>轉發訊息：讓人員把一則訊息傳到別的對話</summary>
    [HttpPost]
    public IActionResult Forward([Bind("source_id")] message row, string? room) => Json(sev.LoadForwarded(row, room, AccountId));

    /// <summary>修改訊息：讓人員改自己傳錯的字</summary>
    [HttpPost]
    public IActionResult Edit([Bind("message_id,text")] message row) => Json(sev.LoadEdited(row, AccountId));

    /// <summary>刪除訊息：讓人員拿掉自己傳的一則</summary>
    [HttpPost]
    public IActionResult Delete(long id) => Json(sev.LoadDeleted(id, AccountId));

    /// <summary>復原刪除訊息：讓人員在 10 秒內拿回刪掉的訊息</summary>
    [HttpPost]
    public IActionResult Restore(long id) => Json(sev.LoadRestored(id));

    /// <summary>釘選訊息：讓人員把重要的訊息留在工具欄</summary>
    [HttpPost]
    public IActionResult Pin(long id) => Json(sev.LoadPinned(id, AccountId));

    /// <summary>取消釘選訊息：讓人員把訊息從工具欄拿掉</summary>
    [HttpPost]
    public IActionResult Unpin(long id) => Json(sev.LoadUnpinned(id, AccountId));

    /// <summary>建立保險箱：讓人員第一次設定鑰匙</summary>
    [HttpPost]
    public IActionResult VaultCreate([Bind("salt,iv,cipher")] vault_entry row) => Json(sev.LoadVaultCreated(row, AccountId));

    /// <summary>儲存帳密：讓人員在保險箱新增、編輯一組帳密</summary>
    [HttpPost]
    public IActionResult VaultSave([Bind("item_id,iv,cipher")] vault_entry row) => Json(sev.LoadVaultSaved(row, AccountId));

    /// <summary>刪除帳密：讓人員拿掉保險箱裡的一組帳密</summary>
    [HttpPost]
    public IActionResult VaultRemove(int id) => Json(sev.LoadVaultRemoved(id, AccountId));

    /// <summary>復原刪除帳密：讓人員在 10 秒內拿回刪掉的帳密</summary>
    [HttpPost]
    public IActionResult VaultRestore(int id) => Json(sev.LoadVaultRestored(id));

    /// <summary>建立對話：讓人員開跟一個人的對話或建群組</summary>
    [HttpPost]
    public IActionResult Group([Bind("name,member_ids")] message row) => Json(sev.LoadGroup(row, AccountId));
}

using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>通訊：跟同事傳訊息，跟自己的對話當備忘錄用</summary>
public class MessengerController(MessengerService sev, IHostApplicationLifetime life) : BaseController
{
    /// <summary>打開通訊：頁面只畫外框和空的容器，清單、對話、文件、釘選打開後跟下面幾個要</summary>
    [HttpGet]
    public IActionResult Index() => View(sev.LoadPage(AccountId));

    /// <summary>左邊的清單：找對話、換顯示的種類</summary>
    [HttpGet]
    public IActionResult Rooms(MessengerLogic.RoomsInput input) =>
        PartialView("Partials/Index/_Rooms", sev.LoadRooms(input));

    /// <summary>中間的對話：看一個對話的每一則</summary>
    [HttpGet]
    public IActionResult Talk(string? room) =>
        PartialView("Partials/Index/_Talk", sev.LoadTalk(room));

    /// <summary>工具欄的釘選：回頭找重要的那幾則</summary>
    [HttpGet]
    public IActionResult Pins(string? room) =>
        PartialView("Partials/Index/_Pins", sev.LoadPins(room));

    /// <summary>工具欄的文件：找這個對話傳過的圖片、文件</summary>
    [HttpGet]
    public IActionResult Files(MessengerLogic.FilesInput input) =>
        PartialView("Partials/Index/_Files", sev.LoadFiles(input));

    /// <summary>轉發、新訊息的對話框：找要傳給誰</summary>
    [HttpGet]
    public IActionResult Targets(MessengerLogic.TargetsInput input) =>
        PartialView("Partials/Index/_Targets", sev.LoadTargets(input));

    /// <summary>每個對話的版本：沒收到即時更新時，畫面定時拿來比</summary>
    [HttpGet]
    public IActionResult Marks() => Json(sev.LoadMarks());

    /// <summary>即時更新：別人傳、改、刪、釘選時，把有變動的對話推給畫面（Server-Sent Events）</summary>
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
            // 瀏覽器關了、站台關閉：收掉這一條
        }
    }

    /// <summary>看圖片、下載文件：save 是 1 時存成檔案</summary>
    [HttpGet]
    public IActionResult Attachment(long id, string? save) =>
        new[] { sev.LoadFile(id) }.OfType<MessengerLogic.FileData>()
            .Select(file => save == "1" ? (IActionResult)File(file.content, file.kind, file.name) : File(file.content, file.kind))
            .DefaultIfEmpty(NotFound()).First();

    /// <summary>複製傳來的帳密：按了才拿帳號和密碼</summary>
    [HttpGet]
    public IActionResult Secret(long id) => Json(sev.LoadSecret(id));

    /// <summary>保險箱：交給瀏覽器解開</summary>
    [HttpGet]
    public IActionResult Vault() => Json(sev.LoadVault(AccountId));

    /// <summary>傳一則字：把話傳給對方</summary>
    [HttpPost]
    public IActionResult Send(MessengerLogic.SendInput input) => Json(sev.LoadSent(input, AccountId));

    /// <summary>附上一個檔：把檔傳給對方</summary>
    [HttpPost]
    public IActionResult Attach(MessengerLogic.AttachInput input, IFormFile? file) => Json(sev.LoadAttached(input, file, AccountId));

    /// <summary>傳一組帳密：把保險箱裡的一組交給對方</summary>
    [HttpPost]
    public IActionResult Card(MessengerLogic.CardInput input) => Json(sev.LoadCarded(input, AccountId));

    /// <summary>轉發一則：把一則傳到別的對話</summary>
    [HttpPost]
    public IActionResult Forward(MessengerLogic.ForwardInput input) => Json(sev.LoadForwarded(input, AccountId));

    /// <summary>修改一則：改自己傳錯的字</summary>
    [HttpPost]
    public IActionResult Edit(MessengerLogic.EditInput input) => Json(sev.LoadEdited(input, AccountId));

    /// <summary>刪除一則：拿掉自己傳的</summary>
    [HttpPost]
    public IActionResult Delete(long? id) => Json(sev.LoadDeleted(id, AccountId));

    /// <summary>復原刪除：刪錯了拿回來</summary>
    [HttpPost]
    public IActionResult Restore(long? id) => Json(sev.LoadRestored(id));

    /// <summary>釘選：把重要的留在工具欄</summary>
    [HttpPost]
    public IActionResult Pin(long? id) => Json(sev.LoadPinned(id, true, AccountId));

    /// <summary>取消釘選：工具欄拿掉那一則</summary>
    [HttpPost]
    public IActionResult Unpin(long? id) => Json(sev.LoadPinned(id, false, AccountId));

    /// <summary>建保險箱：第一次設定鑰匙</summary>
    [HttpPost]
    public IActionResult VaultCreate(MessengerLogic.VaultKeyInput input) => Json(sev.LoadVaultCreated(input, AccountId));

    /// <summary>新增、編輯一組帳密</summary>
    [HttpPost]
    public IActionResult VaultSave(MessengerLogic.VaultItemInput input) => Json(sev.LoadVaultSaved(input, AccountId));

    /// <summary>刪除一組帳密</summary>
    [HttpPost]
    public IActionResult VaultRemove(int? id) => Json(sev.LoadVaultRemoved(id, AccountId));

    /// <summary>復原刪除的帳密：刪錯了拿回來</summary>
    [HttpPost]
    public IActionResult VaultRestore(int? id) => Json(sev.LoadVaultRestored(id));

    /// <summary>新訊息：開跟一個人的對話或建群組</summary>
    [HttpPost]
    public IActionResult Group(MessengerLogic.GroupInput input) => Json(sev.LoadGroup(input, AccountId));
}

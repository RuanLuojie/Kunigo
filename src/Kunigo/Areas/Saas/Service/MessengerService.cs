using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>通訊：把入口收到的值換成 Logic 要的形狀交過去，結果原樣交回</summary>
public class MessengerService(MessengerLogic logic)
{
    /// <summary>打開通訊：一打開看跟自己的對話</summary>
    public MessengerLogic.Page LoadPage(int accountId) =>
        logic.OpenPage(accountId);

    /// <summary>左邊的清單：找對話、換顯示的種類</summary>
    public MessengerLogic.RoomList LoadRooms(MessengerLogic.RoomsInput input) =>
        logic.OpenRooms(input);

    /// <summary>中間的對話：看一個對話的每一則</summary>
    public MessengerLogic.Talk LoadTalk(string? room) =>
        logic.OpenTalk(room);

    /// <summary>工具欄的釘選：回頭找重要的那幾則</summary>
    public MessengerLogic.Pins LoadPins(string? room) =>
        logic.OpenPins(room);

    /// <summary>工具欄的文件：找這個對話傳過的圖片、文件</summary>
    public MessengerLogic.Files LoadFiles(MessengerLogic.FilesInput input) =>
        logic.OpenFiles(input);

    /// <summary>轉發、新訊息的對話框：找要傳給誰</summary>
    public MessengerLogic.RoomList LoadTargets(MessengerLogic.TargetsInput input) =>
        logic.OpenTargets(input);

    /// <summary>每個對話的版本：畫面判斷哪幾個要重畫</summary>
    public List<MessengerLogic.Mark> LoadMarks() =>
        logic.OpenMarks();

    /// <summary>即時更新：有變動的對話一則一則交出去</summary>
    public IAsyncEnumerable<string> LoadChanges(int accountId, CancellationToken stop) =>
        logic.Watch(accountId, stop);

    /// <summary>看圖片、下載文件：拿那一則的檔案</summary>
    public MessengerLogic.FileData? LoadFile(long id) =>
        logic.OpenFile(id);

    /// <summary>複製傳來的帳密：按了才拿密碼</summary>
    public MessengerLogic.Secret LoadSecret(long id) =>
        logic.OpenSecret(id);

    /// <summary>保險箱：交給瀏覽器解開</summary>
    public MessengerLogic.Vault LoadVault(int accountId) =>
        logic.OpenVault(accountId);

    /// <summary>傳一則字：把話傳給對方</summary>
    public PageData.Answer LoadSent(MessengerLogic.SendInput input, int accountId) =>
        logic.Send(input, accountId);

    /// <summary>附上一個檔：把檔傳給對方</summary>
    public PageData.Answer LoadAttached(MessengerLogic.AttachInput input, IFormFile? file, int accountId)
    {
        using var copy = new MemoryStream();
        file?.CopyTo(copy);

        return logic.Attach(input, copy.ToArray(), Path.GetFileName(string.Concat(file?.FileName)), string.Concat(file?.ContentType), accountId);
    }

    /// <summary>傳一組帳密：把保險箱裡的一組交給對方</summary>
    public PageData.Answer LoadCarded(MessengerLogic.CardInput input, int accountId) =>
        logic.Card(input, accountId);

    /// <summary>轉發一則：把一則傳到別的對話</summary>
    public PageData.Answer LoadForwarded(MessengerLogic.ForwardInput input, int accountId) =>
        logic.Forward(input, accountId);

    /// <summary>修改一則：改自己傳錯的字</summary>
    public PageData.Answer LoadEdited(MessengerLogic.EditInput input, int accountId) =>
        logic.Edit(input, accountId);

    /// <summary>刪除一則：拿掉自己傳的</summary>
    public PageData.Answer LoadDeleted(long? id, int accountId) =>
        logic.Delete(id, accountId);

    /// <summary>復原刪除：刪錯了拿回來</summary>
    public PageData.Answer LoadRestored(long? id) =>
        logic.Restore(id);

    /// <summary>釘選、取消釘選：把重要的留在工具欄</summary>
    public PageData.Answer LoadPinned(long? id, bool on, int accountId) =>
        logic.Pin(id, on, accountId);

    /// <summary>建保險箱：第一次設定鑰匙</summary>
    public PageData.Answer LoadVaultCreated(MessengerLogic.VaultKeyInput input, int accountId) =>
        logic.VaultCreate(input, accountId);

    /// <summary>新增、編輯一組帳密</summary>
    public PageData.Answer LoadVaultSaved(MessengerLogic.VaultItemInput input, int accountId) =>
        logic.VaultSave(input, accountId);

    /// <summary>刪除一組帳密</summary>
    public PageData.Answer LoadVaultRemoved(int? id, int accountId) =>
        logic.VaultRemove(id, accountId);

    /// <summary>復原刪除的帳密</summary>
    public PageData.Answer LoadVaultRestored(int? id) =>
        logic.VaultRestore(id);

    /// <summary>新訊息：開跟一個人的對話或建群組</summary>
    public PageData.Answer LoadGroup(MessengerLogic.GroupInput input, int accountId) =>
        logic.Group(input, accountId);
}

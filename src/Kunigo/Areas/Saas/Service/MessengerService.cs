using Models.Kunigo;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>通訊：把畫面送來的搜尋字拆成比對用的字、把上傳的檔讀出來</summary>
public class MessengerService(MessengerLogic logic)
{
    /// <summary>打開通訊：交出登入那一位跟自己的對話</summary>
    public vw_message LoadPage(int accountId) =>
        logic.OpenRoom("p" + accountId)!;

    /// <summary>有沒有保險箱：交出登入那一位設定過鑰匙沒有</summary>
    public bool LoadKeyed() =>
        logic.OpenKeyed();

    /// <summary>對話清單：把搜尋打的字拆成比對用的字，交出清單</summary>
    public List<vw_message> LoadRooms(string? find, string kind, string? now) =>
        logic.OpenRooms(SearchText.Words(find), kind, string.Concat(now));

    /// <summary>一個對話：交出名字那一列</summary>
    public vw_message? LoadRoom(string? room) =>
        logic.OpenRoom(string.Concat(room));

    /// <summary>對話內容：交出一個對話最新的幾則</summary>
    public PageQuery.Found<vw_message> LoadTalk(string? room, int count, long? seek) =>
        logic.OpenTalk(string.Concat(room), count, seek);

    /// <summary>釘選：交出這個對話釘選的訊息</summary>
    public List<vw_message> LoadPins(string? room) =>
        logic.OpenPins(string.Concat(room));

    /// <summary>文件：把搜尋打的字拆成比對用的字，交出圖片和文件</summary>
    public List<vw_message> LoadFiles(string? room, string? find, string? shelf) =>
        logic.OpenFiles(string.Concat(room), SearchText.Words(find), string.Concat(shelf));

    /// <summary>選對話：把搜尋打的字拆成比對用的字，交出轉發、新訊息的對話框</summary>
    public List<vw_message> LoadTargets(string? find, bool people) =>
        logic.OpenTargets(SearchText.Words(find), people);

    /// <summary>對話版本：交出每個對話的版本</summary>
    public List<vw_message> LoadMarks() =>
        logic.OpenMarks();

    /// <summary>即時更新：交出有變動的對話</summary>
    public IAsyncEnumerable<string> LoadChanges(int accountId, CancellationToken stop) =>
        logic.Watch(accountId, stop);

    /// <summary>聽通知：讓背景的監聽把資料庫的通知交給開著通訊的人</summary>
    public Task LoadListen(CancellationToken stop) =>
        logic.Listen(stop);

    /// <summary>附件：交出那一則的檔案</summary>
    public vw_message? LoadFile(long id) =>
        logic.OpenFile(id);

    /// <summary>傳來的帳密：交出帳號和密碼</summary>
    public vw_message LoadSecret(long id) =>
        logic.OpenSecret(id);

    /// <summary>保險箱：交出登入那一位加密的保險箱</summary>
    public List<vw_vault_entry> LoadVault() =>
        logic.OpenVault();

    /// <summary>傳一則字：把話交給對方</summary>
    public PageData.Answer LoadSent(message row, string? room, int accountId) =>
        logic.Send(row, string.Concat(room), accountId);

    /// <summary>附上檔案：把上傳的檔讀出來交給對方</summary>
    public PageData.Answer LoadAttached(message row, string? room, IFormFile? file, int accountId)
    {
        using var copy = new MemoryStream();
        file?.CopyTo(copy);
        row.content = copy.ToArray();
        row.name = Path.GetFileName(string.Concat(file?.FileName));
        row.content_type = string.Concat(file?.ContentType);

        return logic.Attach(row, string.Concat(room), accountId);
    }

    /// <summary>傳帳密：把一組帳密交給對方</summary>
    public PageData.Answer LoadCarded(message row, string? room, int accountId) =>
        logic.Card(row, string.Concat(room), accountId);

    /// <summary>轉發：把一則訊息傳到別的對話</summary>
    public PageData.Answer LoadForwarded(message row, string? room, int accountId) =>
        logic.Forward(row, string.Concat(room), accountId);

    /// <summary>修改訊息：把改好的字存起來</summary>
    public PageData.Answer LoadEdited(message row, int accountId) =>
        logic.Edit(row, accountId);

    /// <summary>刪除訊息：拿掉自己傳的一則</summary>
    public PageData.Answer LoadDeleted(long id, int accountId) =>
        logic.Delete(id, accountId);

    /// <summary>復原刪除：拿回刪掉的訊息</summary>
    public PageData.Answer LoadRestored(long id) =>
        logic.Restore(id);

    /// <summary>釘選：把訊息留在工具欄</summary>
    public PageData.Answer LoadPinned(long id, int accountId) =>
        logic.Pin(id, accountId);

    /// <summary>取消釘選：把訊息從工具欄拿掉</summary>
    public PageData.Answer LoadUnpinned(long id, int accountId) =>
        logic.Unpin(id, accountId);

    /// <summary>建保險箱：把瀏覽器送來的鹽和鎖住的內容存起來</summary>
    public PageData.Answer LoadVaultCreated(vault_entry row, int accountId) =>
        logic.VaultCreate(row, accountId);

    /// <summary>儲存帳密：把瀏覽器鎖好的一組帳密存起來</summary>
    public PageData.Answer LoadVaultSaved(vault_entry row, int accountId) =>
        logic.VaultSave(row, accountId);

    /// <summary>刪除帳密：拿掉保險箱裡的一組帳密</summary>
    public PageData.Answer LoadVaultRemoved(int id, int accountId) =>
        logic.VaultRemove(id, accountId);

    /// <summary>復原帳密：拿回刪掉的帳密</summary>
    public PageData.Answer LoadVaultRestored(int id) =>
        logic.VaultRestore(id);

    /// <summary>新訊息：開對話或建群組</summary>
    public PageData.Answer LoadGroup(message row, int accountId) =>
        logic.Group(row, accountId);
}

using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Service;
using Models.Vault;

namespace Kunigo.Areas.Saas.Store;

/// <summary>通訊的資料：讀 vw_message、vw_vault，寫 message、vault_entry；誰看得到哪幾列由資料庫照登入的人擋</summary>
public class MessengerStore(ServiceDbContext talks, VaultDbContext vaults)
{
    /// <summary>列表讀的欄位：檔案的內容不讀，清單才不會把每個檔都讀進來</summary>
    private static readonly Expression<Func<vw_message, vw_message>> Shown = row => new vw_message
    {
        id = row.id,
        type = row.type,
        room_key = row.room_key,
        room_type = row.room_type,
        peer_id = row.peer_id,
        name = row.name,
        tail = row.tail,
        letter = row.letter,
        member_count = row.member_count,
        member_text = row.member_text,
        member_names = row.member_names,
        state = row.state,
        position = row.position,
        last_at = row.last_at,
        account_id = row.account_id,
        mine = row.mine,
        at_text = row.at_text,
        text = row.text,
        title = row.title,
        size_text = row.size_text,
        content_type = row.content_type,
        width = row.width,
        height = row.height,
        secret = row.secret,
        reply_id = row.reply_id,
        reply_name = row.reply_name,
        reply_text = row.reply_text,
        forwarded = row.forwarded,
        pinned_at = row.pinned_at,
        word = row.word,
        find_text = row.find_text,
        closed_text = row.closed_text,
        mark = row.mark,
        created_at = row.created_at,
    };

    #region 專用查詢方法

    /// <summary>讀一則：看圖片、下載文件時要檔案的內容</summary>
    public vw_message? QueryMessageItem(long id) =>
        talks.vw_messages.FirstOrDefault(row => row.id == id && row.type != "room");

    /// <summary>讀對話和訊息：清單、對話、釘選、文件都照條件拿</summary>
    public PageQuery.Found<vw_message> QueryMessageItems(PageQuery.Search search) =>
        PageQuery.Find(talks.vw_messages, search, Shown);

    /// <summary>讀保險箱：登入那一位的 AD、鹽、回合數和加密後的帳密，交給他的瀏覽器解開</summary>
    public PageQuery.Found<vw_vault> QueryVaultItems(PageQuery.Search search) =>
        PageQuery.Find(vaults.vw_vaults, search, row => new vw_vault
        {
            id = row.id,
            type = row.type,
            account_id = row.account_id,
            owner_no = row.owner_no,
            salt = row.salt,
            iterations = row.iterations,
            iv = row.iv,
            cipher = row.cipher,
            seat = row.seat,
        });

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫 message：一件事新增一列，寫好的列帶回編號</summary>
    public void InsertMessageList(IReadOnlyList<message> rows)
    {
        talks.messages.AddRange(rows);
        talks.SaveChanges();
    }

    /// <summary>刪 message：刪除的復原是刪掉 delete 那一列，只刪得到自己寫的</summary>
    public void DeleteMessageList(IReadOnlyList<long> ids) =>
        talks.messages.Where(row => ids.Contains(row.id)).ExecuteDelete();

    /// <summary>寫 vault_entry：建保險箱、加一組、換掉一組、移掉一組，一件事新增一列，寫好的列帶回編號</summary>
    public void InsertVaultEntryList(IReadOnlyList<vault_entry> rows)
    {
        vaults.vault_entries.AddRange(rows);
        vaults.SaveChanges();
    }

    /// <summary>刪 vault_entry：移掉一組的復原是刪掉 remove 那一列，只刪得到自己寫的</summary>
    public void DeleteVaultEntryList(IReadOnlyList<int> ids) =>
        vaults.vault_entries.Where(row => ids.Contains(row.id)).ExecuteDelete();

    #endregion
}

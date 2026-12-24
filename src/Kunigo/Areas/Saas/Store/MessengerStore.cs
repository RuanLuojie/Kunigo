using System.Linq.Expressions;
using System.Runtime.CompilerServices;
using System.Threading.Channels;
using Microsoft.EntityFrameworkCore;
using Models.Kunigo;
using Npgsql;

namespace Kunigo.Areas.Saas.Store;

/// <summary>通訊的資料：讀寫訊息和保險箱，聽訊息有變動的通知</summary>
public class MessengerStore(KunigoDbContext talks, MessengerStore.ListenSettings settings)
{
    /// <summary>要讀的欄位：畫面要顯示的欄；說過的話只有找字時才讀，檔案內容、密碼只有拿一則時才讀</summary>
    private static Expression<Func<vw_message, vw_message>> Shown(bool said, bool one) => row => new vw_message
    {
        id = row.id,
        type = row.type,
        room_key = row.room_key,
        room_type = row.room_type,
        peer_id = row.peer_id,
        name = row.name,
        tail = row.tail,
        letter = row.letter,
        member_text = row.member_text,
        state = row.state,
        mine = row.mine,
        at_text = row.at_text,
        text = row.text,
        title = row.title,
        size_text = row.size_text,
        width = row.width,
        height = row.height,
        reply_id = row.reply_id,
        reply_name = row.reply_name,
        reply_text = row.reply_text,
        forwarded = row.forwarded,
        word = row.word,
        closed_text = row.closed_text,
        hint_text = row.hint_text,
        most_members = row.most_members,
        mark = row.mark,
        group_id = row.group_id,
        member_ids = row.member_ids,
        words = said ? row.words : string.Empty,
        content = one ? row.content : null,
        content_type = one ? row.content_type : null,
        secret = one ? row.secret : null,
    };

    /// <summary>保險箱要讀的欄位：瀏覽器解開要用的欄</summary>
    private static readonly Expression<Func<vw_vault_entry, vw_vault_entry>> Locked = row => new vw_vault_entry
    {
        id = row.id,
        type = row.type,
        owner_no = row.owner_no,
        salt = row.salt,
        iterations = row.iterations,
        iv = row.iv,
        cipher = row.cipher,
    };

    #region 專用查詢方法

    /// <summary>單一列：看圖片、下載文件、複製帳密時拿一則的完整內容，傳、轉發時拿一個對話的群組和看得到的人</summary>
    public vw_message? QueryMessageItem(IReadOnlyList<PageQuery.Term> terms) =>
        PageQuery.First(talks.vw_messages, terms, Shown(false, true));

    /// <summary>對話和訊息：清單、對話、釘選、文件、對話框照條件拿</summary>
    public PageQuery.Found<vw_message> QueryMessageItems(PageQuery.Search search, string? open = null, bool said = false) =>
        PageQuery.Find(talks.vw_messages.Where(row => open == null || row.state == "listed" || row.room_key == open), search, Shown(said, false));

    /// <summary>保險箱：拿登入那一位的保險箱的每一列</summary>
    public PageQuery.Found<vw_vault_entry> QueryVaultItems(PageQuery.Search search) =>
        PageQuery.Find(talks.vw_vault_entries, search, Locked);

    /// <summary>訊息有變動的通知：讓開著通訊的人即時看到別人傳、改、刪、釘選</summary>
    public async IAsyncEnumerable<string> ListenMessageChanged([EnumeratorCancellation] CancellationToken stop)
    {
        var notes = Channel.CreateUnbounded<string>();
        await using var listen = new NpgsqlConnection(settings.ListenConnectionString);
        await listen.OpenAsync(stop);
        listen.Notification += (_, note) => notes.Writer.TryWrite(note.Payload);
        await using (var command = new NpgsqlCommand("LISTEN message_changed", listen))
        {
            await command.ExecuteNonQueryAsync(stop);
        }

        yield return "*";

        while (!stop.IsCancellationRequested)
        {
            await listen.WaitAsync(stop);
            while (notes.Reader.TryRead(out var payload))
            {
                yield return payload;
            }
        }
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫訊息：把傳、改、刪、釘選、建群組記成一列</summary>
    public void InsertMessageList(IReadOnlyList<message> rows)
    {
        talks.messages.UpdateRange(rows);
        talks.SaveChanges();
    }

    /// <summary>刪訊息：復原刪除時拿掉刪除那一列</summary>
    public void DeleteMessageList(IReadOnlyList<long> ids)
    {
        ids.ToList().ForEach(id => talks.Entry(new message { id = id }).State = EntityState.Deleted);
        talks.SaveChanges();
    }

    /// <summary>記下打開保險箱：每一次打開都記一筆（vault_entry.log_vault）</summary>
    public void InsertVaultOpened() =>
        talks.Database.ExecuteSql($"SELECT vault_entry.log_vault('vault_open')");

    /// <summary>寫保險箱：把建保險箱、加一組、換一組、移掉一組記成一列</summary>
    public void InsertVaultEntryList(IReadOnlyList<vault_entry> rows)
    {
        talks.vault_entries.UpdateRange(rows);
        talks.SaveChanges();
    }

    /// <summary>刪保險箱的列：復原刪掉的帳密時拿掉移掉那一列</summary>
    public void DeleteVaultEntryList(IReadOnlyList<int> ids)
    {
        ids.ToList().ForEach(id => talks.Entry(new vault_entry { id = id }).State = EntityState.Deleted);
        talks.SaveChanges();
    }

    #endregion

    #region 模型

    /// <summary>監聽設定：聽通知用的連線</summary>
    public class ListenSettings
    {
        /// <summary>監聽連線：kunigo 庫的連線，不進連線池</summary>
        public string ListenConnectionString { get; set; } = string.Empty;
    }

    #endregion
}

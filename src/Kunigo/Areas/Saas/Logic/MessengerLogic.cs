using System.Runtime.CompilerServices;
using System.Text.Json;
using Models.Kunigo;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>通訊：讓人員跟同事傳訊息，跟自己的對話當備忘錄</summary>
public class MessengerLogic(MessengerStore store, MessengerHub hub)
{
    /// <summary>讀取上限：一個對話的訊息、清單的對話一次最多讀幾列</summary>
    private const int Most = 5000;

    #region 讀

    /// <summary>一個對話：給名字那一列要的名稱、人數、能不能再傳</summary>
    public vw_message? OpenRoom(string room) =>
        store.QueryMessageItem([new() { field = nameof(vw_message.type), value = "room" }, new() { field = nameof(vw_message.room_key), value = room }]);

    /// <summary>有沒有保險箱：決定鑰匙那一欄是打開還是設定</summary>
    public bool OpenKeyed() =>
        store.QueryVaultItems(new PageQuery.Search { terms = [new() { field = nameof(vw_vault_entry.type), value = "key" }], take = 1 }).total > 0;

    /// <summary>對話清單：讓人員看「工具」選的那一種對話，搜尋時列符合的對話、第二行寫有那個字的那一行</summary>
    public List<vw_message> OpenRooms(List<string> words, string kind, string now)
    {
        var rows = store.QueryMessageItems(new PageQuery.Search
        {
            terms =
            [
                new() { field = nameof(vw_message.type), value = "room" },
                .. kind == "all" ? Array.Empty<PageQuery.Term>() : [new() { field = nameof(vw_message.room_type), value = kind }],
                .. words.Select(word => new PageQuery.Term { field = nameof(vw_message.find_text), how = "has", value = word }),
            ],
            take = Most,
        }, words.Count == 0 ? now : null, words.Count > 0).rows;
        rows.ForEach(row => row.words = SearchText.Line(row.name, row.words, words));

        return rows;
    }

    /// <summary>對話內容：讓人員看一個對話最新的幾則，舊的在上；往上捲、找某一則時多拿更早的</summary>
    public PageQuery.Found<vw_message> OpenTalk(string room, int count, long? seek) =>
        store.QueryMessageItems(new PageQuery.Search
        {
            terms = [new() { field = nameof(vw_message.type), how = "not", value = "room" }, new() { field = nameof(vw_message.room_key), value = room }],
            take = count,
            seek = seek?.ToString(),
            last = true,
        });

    /// <summary>釘選：讓人員看這個對話釘選的每一則，後釘的在上</summary>
    public List<vw_message> OpenPins(string room) =>
        store.QueryMessageItems(new PageQuery.Search
        {
            terms = [new() { field = nameof(vw_message.type), how = "not", value = "room" }, new() { field = nameof(vw_message.room_key), value = room }, new() { field = nameof(vw_message.state), value = "pinned" }],
            sort = nameof(vw_message.pin_position),
            take = Most,
        }).rows;

    /// <summary>文件：讓人員看這個對話的圖片和文件，新的在前，可以找檔名；沒點開哪一段時每一段先看三個</summary>
    public List<vw_message> OpenFiles(string room, List<string> words, string shelf) =>
        [.. (shelf == string.Empty ? new[] { "photo", "file" } : [shelf]).SelectMany(type => store.QueryMessageItems(new PageQuery.Search
        {
            terms =
            [
                new() { field = nameof(vw_message.type), value = type },
                new() { field = nameof(vw_message.room_key), value = room },
                .. words.Select(word => new PageQuery.Term { field = nameof(vw_message.find_text), how = "has", value = word }),
            ],
            sort = nameof(vw_message.shelf_position),
            take = shelf == string.Empty ? 3 : Most,
        }).rows)];

    /// <summary>選對話：讓人員在轉發、新訊息時找還傳得到的對話，新訊息只列同事</summary>
    public List<vw_message> OpenTargets(List<string> words, bool people) =>
        store.QueryMessageItems(new PageQuery.Search
        {
            terms =
            [
                new() { field = nameof(vw_message.type), value = "room" },
                new() { field = nameof(vw_message.closed_text), value = string.Empty },
                .. people ? new PageQuery.Term[] { new() { field = nameof(vw_message.room_type), value = "one" }, new() { field = nameof(vw_message.tail), value = string.Empty } } : [],
                .. words.Select(word => new PageQuery.Term { field = nameof(vw_message.seek_text), how = "has", value = word }),
            ],
            sort = nameof(vw_message.pick_position),
            take = Most,
        }).rows;

    /// <summary>對話版本：讓畫面比對哪幾個對話換了要重畫</summary>
    public List<vw_message> OpenMarks() =>
        [.. store.QueryMessageItems(new PageQuery.Search { terms = [new() { field = nameof(vw_message.type), value = "room" }], take = Most }).rows
            .Select(row => new vw_message { room_key = row.room_key, mark = row.mark })];

    /// <summary>即時更新：讓開著通訊的畫面收到有變動的對話，沒變動時每 25 秒送一行保持連線，10 分鐘後重接</summary>
    public async IAsyncEnumerable<string> Watch(int accountId, [EnumeratorCancellation] CancellationToken stop)
    {
        var channel = hub.Join(accountId);
        var until = DateTime.UtcNow.AddMinutes(10);

        try
        {
            yield return "retry: 3000\n\n";

            while (!stop.IsCancellationRequested && DateTime.UtcNow < until)
            {
                await Task.WhenAny(channel.Reader.WaitToReadAsync(stop).AsTask(), Task.Delay(TimeSpan.FromSeconds(25), stop));
                var rooms = new List<string>();
                while (channel.Reader.TryRead(out var room))
                {
                    rooms.Add(room);
                }

                yield return rooms.Count == 0 ? ": \n\n" : "data: " + string.Join(' ', rooms.Distinct()) + "\n\n";
            }
        }
        finally
        {
            hub.Leave(channel);
        }
    }

    /// <summary>聽通知：把資料庫說有變動的對話交給開著通訊、看得到它的人</summary>
    public async Task Listen(CancellationToken stop)
    {
        await foreach (var payload in store.ListenMessageChanged(stop))
        {
            var rooms = payload == "*" ? null : JsonSerializer.Deserialize<Dictionary<int, string>>(payload)!;

            hub.Watchers.Where(one => rooms == null || rooms.ContainsKey(one.Value)).ToList().ForEach(one => one.Key.Writer.TryWrite(rooms == null ? "*" : rooms[one.Value]));
        }
    }

    /// <summary>附件：讓人員看圖片、下載文件</summary>
    public vw_message? OpenFile(long id) =>
        store.QueryMessageItem([new() { field = nameof(vw_message.id), value = id.ToString() }]);

    /// <summary>傳來的帳密：讓人員按了複製時才拿到帳號和密碼</summary>
    public vw_message OpenSecret(long id) =>
        store.QueryMessageItem([new() { field = nameof(vw_message.id), value = id.ToString() }, new() { field = nameof(vw_message.type), value = "card" }]) is { } row
            ? new vw_message { id = row.id, text = row.text, secret = row.secret }
            : new vw_message();

    /// <summary>保險箱：讓登入那一位的瀏覽器拿到加密的保險箱，用鑰匙解開或建一個</summary>
    public List<vw_vault_entry> OpenVault()
    {
        store.InsertVaultOpened();

        return store.QueryVaultItems(new PageQuery.Search { take = Most }).rows;
    }

    #endregion

    #region 寫

    /// <summary>傳一則字：讓人員把話傳給對方，回覆時帶著被回覆的那一則</summary>
    public PageData.Answer Send(message row, string room, int accountId)
    {
        var place = store.QueryMessageItem([new() { field = nameof(vw_message.type), value = "room" }, new() { field = nameof(vw_message.room_key), value = room }]);
        row.type = "text";
        row.room_id = place?.group_id;
        row.member_ids = [.. place?.member_ids ?? []];
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已傳送", row.id.ToString());
    }

    /// <summary>附上檔案：讓人員把一個檔傳成一則，圖片直接看得到</summary>
    public PageData.Answer Attach(message row, string room, int accountId)
    {
        var place = store.QueryMessageItem([new() { field = nameof(vw_message.type), value = "room" }, new() { field = nameof(vw_message.room_key), value = room }]);
        row.type = "file";
        row.room_id = place?.group_id;
        row.member_ids = [.. place?.member_ids ?? []];
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已傳送", row.id.ToString());
    }

    /// <summary>傳帳密：讓人員把保險箱裡的一組帳密傳給對方，密碼鎖住才存</summary>
    public PageData.Answer Card(message row, string room, int accountId)
    {
        var place = store.QueryMessageItem([new() { field = nameof(vw_message.type), value = "room" }, new() { field = nameof(vw_message.room_key), value = room }]);
        row.type = "card";
        row.room_id = place?.group_id;
        row.member_ids = [.. place?.member_ids ?? []];
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已傳送", row.id.ToString());
    }

    /// <summary>轉發：讓人員把一則訊息照抄到選的對話，上面多一行「轉發」</summary>
    public PageData.Answer Forward(message row, string room, int accountId)
    {
        var place = store.QueryMessageItem([new() { field = nameof(vw_message.type), value = "room" }, new() { field = nameof(vw_message.room_key), value = room }]);
        row.type = "forward";
        row.room_id = place?.group_id;
        row.member_ids = [.. place?.member_ids ?? []];
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已轉發給 " + place?.name + place?.tail, row.id.ToString());
    }

    /// <summary>修改訊息：讓人員改自己傳的一則字</summary>
    public PageData.Answer Edit(message row, int accountId)
    {
        row.type = "edit";
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已儲存", row.id.ToString());
    }

    /// <summary>刪除訊息：讓人員刪掉自己傳的一則，10 秒內可以復原</summary>
    public PageData.Answer Delete(long id, int accountId)
    {
        var row = new message { type = "delete", message_id = id, account_id = accountId };
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已刪除一則訊息", row.id.ToString());
    }

    /// <summary>復原刪除：讓刪掉的訊息回到原本的位置</summary>
    public PageData.Answer Restore(long id)
    {
        store.DeleteMessageList([id]);

        return PageData.Answer.Success("已復原");
    }

    /// <summary>釘選：讓整個對話都看得到這一則釘選了</summary>
    public PageData.Answer Pin(long id, int accountId)
    {
        var row = new message { type = "pin", message_id = id, account_id = accountId };
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已釘選", row.id.ToString());
    }

    /// <summary>取消釘選：讓這一則從釘選拿掉</summary>
    public PageData.Answer Unpin(long id, int accountId)
    {
        var row = new message { type = "unpin", message_id = id, account_id = accountId };
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已取消釘選", row.id.ToString());
    }

    /// <summary>新訊息：讓人員勾一個人開跟他的對話，勾兩個人以上建群組</summary>
    public PageData.Answer Group(message row, int accountId)
    {
        if (row.member_ids.Count == 1)
        {
            return PageData.Answer.Success("已開啟", "p" + row.member_ids[0]);
        }

        row.type = "group";
        row.account_id = accountId;
        store.InsertMessageList([row]);

        return PageData.Answer.Success("已建立群組", "g" + row.id);
    }

    /// <summary>建保險箱：讓人員第一次設定鑰匙，站台只存鹽和鎖住的內容</summary>
    public PageData.Answer VaultCreate(vault_entry row, int accountId)
    {
        row.type = "key";
        row.owner_no = string.Empty;
        row.account_id = accountId;
        store.InsertVaultEntryList([row]);

        return PageData.Answer.Success("已建立保險箱", row.id.ToString());
    }

    /// <summary>儲存帳密：讓人員在保險箱新增、編輯一組帳密，站台只存鎖住的內容</summary>
    public PageData.Answer VaultSave(vault_entry row, int accountId)
    {
        row.type = row.item_id == null ? "item" : "change";
        row.owner_no = string.Empty;
        row.account_id = accountId;
        store.InsertVaultEntryList([row]);

        return PageData.Answer.Success("已儲存", row.id.ToString());
    }

    /// <summary>刪除帳密：讓人員拿掉保險箱裡的一組，10 秒內可以復原</summary>
    public PageData.Answer VaultRemove(int id, int accountId)
    {
        var row = new vault_entry { type = "remove", owner_no = string.Empty, item_id = id, account_id = accountId };
        store.InsertVaultEntryList([row]);

        return PageData.Answer.Success("已刪除", row.id.ToString());
    }

    /// <summary>復原帳密：讓刪掉的帳密回到保險箱</summary>
    public PageData.Answer VaultRestore(int id)
    {
        store.DeleteVaultEntryList([id]);

        return PageData.Answer.Success("已復原");
    }

    #endregion
}

using System.ComponentModel.DataAnnotations;
using System.Runtime.CompilerServices;
using System.Text;
using Microsoft.EntityFrameworkCore;
using Models.Service;
using Models.Vault;
using Npgsql;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>通訊：跟同事傳訊息，跟自己的對話當備忘錄用</summary>
public class MessengerLogic(MessengerStore store, MessengerListener listener)
{
    /// <summary>群組上限：自己算一個，最多幾個人</summary>
    private const int Limit = 10;

    /// <summary>一則字的上限：最多幾個字</summary>
    private const int TextMost = 4000;

    /// <summary>群組名稱的上限：最多幾個字</summary>
    private const int NameMost = 30;

    /// <summary>一個檔的上限：20 MB，跟 WebMail 的附件一樣</summary>
    private const int FileMost = 20 * 1024 * 1024;

    /// <summary>一次最多讀幾列：一個對話的訊息、清單的對話都在這個數以內</summary>
    private const int Most = 5000;

    /// <summary>保險箱推金鑰的回合數：PBKDF2-SHA256，OWASP Password Storage Cheat Sheet 建議 600000</summary>
    private const int Rounds = 600000;

    /// <summary>密碼放多久該換：PCI DSS 4.0 第 8.3.9 條，90 天</summary>
    private const int RotateDays = 90;

    /// <summary>清單「工具」的三種顯示：代號對到名稱</summary>
    private static readonly Dictionary<string, string> Kinds = new() { ["all"] = "全部", ["one"] = "個人", ["group"] = "群組" };

    /// <summary>資料庫擋下的原因：限制的名稱對到給使用者看的字</summary>
    private static readonly Dictionary<string, string> Checks = new()
    {
        ["message_target_check"] = "找不到這一則訊息，可能已經刪了",
        ["message_own_check"] = "只能修改、刪除自己傳的訊息",
        ["message_edit_check"] = "圖片、文件、帳密不能修改",
        ["message_room_check"] = "找不到這個群組",
        ["message_member_check"] = "不在這個對話裡",
        ["message_text_check"] = "訊息要打字，最多 4,000 個字",
        ["message_size_check"] = "一個檔最大 20 MB",
        ["message_members_check"] = "群組最多 10 個人（自己算一個）",
        ["message_group_check"] = "群組要選兩個人以上，名稱最多 30 個字",
        ["message_undo_check"] = "只能復原刪除",
        ["vault_entry_undo_check"] = "只能復原刪掉的帳密",
        ["vault_entry_one_key"] = "已經有保險箱了",
    };

    #region 讀

    /// <summary>打開通訊：一打開看跟自己的對話</summary>
    public Page OpenPage(int accountId) => new() { me = "p" + accountId, keyed = OpenVault(accountId).key != null };

    /// <summary>左邊的清單：「工具」選的那一種對話，搜尋時列名字或訊息符合的，第二行寫符合的那一則</summary>
    public RoomList OpenRooms(RoomsInput input)
    {
        var tokens = Asks(input.find);
        var kind = new[] { string.Concat(input.kind) }.Where(Kinds.ContainsKey).DefaultIfEmpty("all").First();
        var terms = new List<PageQuery.Term> { Is(nameof(vw_message.type), "room") }
            .Concat(new[] { Is(nameof(vw_message.room_type), kind) }.Where(_ => kind != "all"))
            .Concat(new[] { Is(nameof(vw_message.state), "listed") }.Where(_ => tokens.Count == 0))
            .Concat(tokens.Select(token => Has(nameof(vw_message.find_text), token)))
            .ToList();
        var listed = Find(terms, nameof(vw_message.position), false);

        var opened = new[] { string.Concat(input.now) }
            .Where(now => tokens.Count == 0 && now != string.Empty && listed.All(row => row.room_key != now))
            .SelectMany(now => Find([.. terms.Where(term => term.field != nameof(vw_message.state)), Is(nameof(vw_message.room_key), now)], nameof(vw_message.position), false))
            .ToList();
        var rooms = listed.Concat(opened).OrderBy(row => row.position, StringComparer.Ordinal).ThenBy(row => row.id).ToList();

        var asked = rooms.Select(row => (row, ask: tokens.FirstOrDefault(token => !Flat(string.Concat(row.name)).low.Contains(token, StringComparison.Ordinal)))).ToList();
        var hits = asked.Select(one => one.ask).OfType<string>().Distinct()
            .ToDictionary(ask => ask, ask => Find([Not(nameof(vw_message.type), "room"), Has(nameof(vw_message.find_text), ask)], nameof(vw_message.id), false));

        return new RoomList
        {
            rows = [.. asked.Select(one => Room(one.row, tokens, string.Concat(input.now),
                new[] { one.ask }.OfType<string>().SelectMany(ask => hits[ask].Where(hit => hit.room_key == one.row.room_key).Take(1).Select(hit => Snip(string.Concat(hit.word), ask))).FirstOrDefault()))],
            blank = tokens.Count > 0 ? "找不到「" + string.Concat(input.find).Trim() + "」" : "還沒有群組；按「＋」選兩個人以上",
            kind = kind,
            name = Kinds[kind] + "對話",
        };
    }

    /// <summary>中間的對話：名字那一列和每一則訊息，舊的在上</summary>
    public Talk OpenTalk(string? room)
    {
        var held = Find([Is(nameof(vw_message.type), "room"), Is(nameof(vw_message.room_key), string.Concat(room))], nameof(vw_message.id), false);

        return held.Select(row => new Talk
        {
            found = true,
            room = Room(row, [], string.Concat(room), null),
            rows = [.. Messages(string.Concat(room)).Select(Message)],
            hint = string.Concat(row.closed_text) != string.Empty ? row.closed_text! : "傳送訊息給 " + row.name,
            closed = string.Concat(row.closed_text) != string.Empty,
            mark = string.Concat(row.mark),
        }).DefaultIfEmpty(new Talk()).First();
    }

    /// <summary>工具欄的釘選：這個對話釘選的每一則，後釘的在上面</summary>
    public Pins OpenPins(string? room) => new()
    {
        room = string.Concat(room),
        rows = [.. Find([Not(nameof(vw_message.type), "room"), Is(nameof(vw_message.room_key), string.Concat(room)), Is(nameof(vw_message.state), "pinned")],
            nameof(vw_message.pinned_at), true).Select(Message)],
    };

    /// <summary>工具欄的文件：這個對話的圖片和文件，新的在前；有打字時圖片找檔名（還沒接上向量查詢），文件找檔名</summary>
    public Files OpenFiles(FilesInput input)
    {
        var tokens = Asks(input.look);
        var asked = string.Concat(input.look).Trim();
        var shelf = new[] { string.Concat(input.shelf) }.Where(one => one is "photo" or "file").FirstOrDefault() ?? string.Empty;
        var shelves = new[]
        {
            (code: "photo", name: "圖片", blank: asked != string.Empty ? "找不到像「" + asked + "」的圖片" : "這個對話還沒有圖片"),
            (code: "file", name: "文件", blank: asked != string.Empty ? "找不到「" + asked + "」的文件" : "這個對話還沒有文件"),
        }.Select(one => new Shelf
        {
            code = one.code,
            name = one.name,
            blank = one.blank,
            rows = [.. Find([Is(nameof(vw_message.type), one.code), Is(nameof(vw_message.room_key), string.Concat(input.room)), .. tokens.Select(token => Has(nameof(vw_message.find_text), token))],
                nameof(vw_message.id), true, shelf == string.Empty ? 3 : Most).Select(Message)],
        }).Where(one => shelf == string.Empty || one.code == shelf).ToList();

        return new Files { room = string.Concat(input.room), look = string.Concat(input.look), shelf = shelf, shelves = shelves };
    }

    /// <summary>轉發的對話框、新訊息的對話框：名字符合、還傳得到的對話；新訊息只列同事，勾了的打勾</summary>
    public RoomList OpenTargets(TargetsInput input)
    {
        var tokens = Asks(input.find);
        var people = input.people == "1";
        var chosen = string.Concat(input.chosen).Split(' ', StringSplitOptions.RemoveEmptyEntries).ToList();
        var rows = Find([Is(nameof(vw_message.type), "room"), Is(nameof(vw_message.closed_text), string.Empty), .. new[] { Is(nameof(vw_message.room_type), "one"), Is(nameof(vw_message.tail), string.Empty) }.Where(_ => people),
            .. tokens.Select(token => Has(nameof(vw_message.seek_text), token))], nameof(vw_message.position), false);

        return new RoomList
        {
            rows = [.. rows.Select(row => Room(row, tokens, string.Empty, null)).Select(row => { row.picked = chosen.Contains(string.Concat(row.peer)); row.off = !row.picked && chosen.Count + 1 >= Limit; return row; })],
            blank = "找不到「" + string.Concat(input.find).Trim() + "」",
            kind = people ? "people" : "targets",
            name = string.Empty,
        };
    }

    /// <summary>每個對話的版本：畫面跟自己手上的比，換了的才重畫</summary>
    public List<Mark> OpenMarks() =>
        [.. Find([Is(nameof(vw_message.type), "room")], nameof(vw_message.id), false).Select(row => new Mark { room = string.Concat(row.room_key), mark = string.Concat(row.mark) })];

    /// <summary>即時更新：開著通訊時一直送；有變動的對話送它的代號，沒有就每 25 秒送一行空的讓連線不斷；10 分鐘後收掉，瀏覽器自己重接，重接時重新認人</summary>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="stop">瀏覽器關了、站台關閉</param>
    public async IAsyncEnumerable<string> Watch(int accountId, [EnumeratorCancellation] CancellationToken stop)
    {
        var channel = listener.Join(accountId);
        var until = DateTime.UtcNow.AddMinutes(10);

        try
        {
            // 斷線後瀏覽器 3 秒重接
            yield return "retry: 3000\n\n";

            while (!stop.IsCancellationRequested && DateTime.UtcNow < until)
            {
                // 等有變動，最多 25 秒；一次把排著的都拿出來，同一個對話只送一次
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
            listener.Leave(channel);
        }
    }

    /// <summary>看圖片、下載文件：那一則的檔案</summary>
    public FileData? OpenFile(long id) =>
        new[] { store.QueryMessageItem(id) }.OfType<vw_message>().Where(row => row.content != null)
            .Select(row => new FileData { content = row.content!, kind = string.Concat(row.content_type).Length > 0 ? row.content_type! : "application/octet-stream", name = string.Concat(row.title) })
            .FirstOrDefault();

    /// <summary>複製傳來的帳密的密碼：按了才跟站台要，畫面上不放密碼</summary>
    public Secret OpenSecret(long id) =>
        Find([Is(nameof(vw_message.id), id.ToString()), Is(nameof(vw_message.type), "card")], nameof(vw_message.id), false)
            .Select(row => new Secret { found = true, user = string.Concat(row.text), secret = string.Concat(row.secret) }).DefaultIfEmpty(new Secret()).First();

    /// <summary>保險箱：登入那一位的 AD、鹽、回合數、驗證字和每一組帳密的亂碼，由他的瀏覽器用鑰匙解開；還沒有保險箱時只有 AD 和回合數，給瀏覽器建一個</summary>
    public Vault OpenVault(int accountId)
    {
        var rows = store.QueryVaultItems(new PageQuery.Search
        {
            terms = [Is(nameof(Models.Vault.vw_vault.account_id), accountId.ToString())],
            sort = nameof(Models.Vault.vw_vault.seat),
            take = Most,
        }).rows;

        return new Vault
        {
            owner = rows.Where(row => row.type == "account").Select(row => string.Concat(row.owner_no)).FirstOrDefault() ?? string.Empty,
            rounds = Rounds,
            key = rows.Where(row => row.type == "key").Select(row => new VaultKey
            {
                salt = Convert.ToBase64String(row.salt ?? []),
                iterations = row.iterations ?? 0,
                iv = Convert.ToBase64String(row.iv ?? []),
                cipher = Convert.ToBase64String(row.cipher ?? []),
            }).FirstOrDefault(),
            items = [.. rows.Where(row => row.type == "item").Select(row => new VaultItem
            {
                id = row.id ?? 0,
                iv = Convert.ToBase64String(row.iv ?? []),
                cipher = Convert.ToBase64String(row.cipher ?? []),
            })],
        };
    }

    #endregion

    #region 寫

    /// <summary>傳一則字：回覆時帶著被回覆的那一則</summary>
    public PageData.Answer Send(SendInput input, int accountId)
    {
        var text = string.Concat(input.text).ReplaceLineEndings("\n").Trim();
        var room = Target(input.room, accountId);

        var reasons = new[]
        {
            (when: room == null, text: "找不到這個對話"),
            (when: string.Concat(room?.closed_text) != string.Empty, text: string.Concat(room?.closed_text)),
            (when: text == string.Empty, text: "要打字"),
            (when: text.Length > TextMost, text: "訊息最多 4,000 個字"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message { type = "text", text = text, reply_id = input.reply }, room, accountId, "已傳送");
    }

    /// <summary>附上一個檔：一個檔一則，圖片直接看得到，其他的是文件</summary>
    public PageData.Answer Attach(AttachInput input, byte[] content, string name, string kind, int accountId)
    {
        var room = Target(input.room, accountId);
        var photo = kind.StartsWith("image/", StringComparison.OrdinalIgnoreCase) && input.width > 0 && input.height > 0;

        var reasons = new[]
        {
            (when: room == null, text: "找不到這個對話"),
            (when: string.Concat(room?.closed_text) != string.Empty, text: string.Concat(room?.closed_text)),
            (when: content.Length == 0, text: "「" + name + "」是空的檔"),
            (when: content.Length > FileMost, text: "「" + name + "」超過 20 MB"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message
        {
            type = photo ? "photo" : "file",
            name = new string([.. name.Take(255)]),
            content = content,
            content_type = new string([.. kind.Take(100)]),
            size = content.Length,
            width = photo ? input.width : null,
            height = photo ? input.height : null,
            reply_id = input.reply,
        }, room, accountId, "已傳送");
    }

    /// <summary>傳一組帳密：保險箱在瀏覽器解開的那一組，密碼用 service 庫的鑰匙鎖住才存</summary>
    public PageData.Answer Card(CardInput input, int accountId)
    {
        var room = Target(input.room, accountId);
        var name = string.Concat(input.name).Trim();

        var reasons = new[]
        {
            (when: room == null, text: "找不到這個對話"),
            (when: string.Concat(room?.closed_text) != string.Empty, text: string.Concat(room?.closed_text)),
            (when: name == string.Empty, text: "這一組沒有名稱"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message { type = "card", name = name, text = string.Concat(input.user), secret_plain = string.Concat(input.pass) }, room, accountId, "已傳送");
    }

    /// <summary>轉發一則到選的那個對話：內容照抄，那一則上面多一行「轉發」</summary>
    public PageData.Answer Forward(ForwardInput input, int accountId)
    {
        var source = new[] { input.id }.OfType<long>().Select(store.QueryMessageItem).OfType<vw_message>().FirstOrDefault();
        var room = Target(input.room, accountId);

        var reasons = new[]
        {
            (when: source == null, text: "找不到這一則訊息，可能已經刪了"),
            (when: room == null, text: "找不到要轉發的對話"),
            (when: string.Concat(room?.closed_text) != string.Empty, text: string.Concat(room?.closed_text)),
        }.Where(one => one.when).Select(one => one.text).ToList();

        var answer = Write(reasons, () => new message
        {
            type = source!.type!,
            text = source.text,
            name = source.title,
            content = source.content,
            content_type = source.content_type,
            size = source.content?.Length,
            width = source.width,
            height = source.height,
            secret_plain = source.secret,
            source_id = source.id,
        }, room, accountId, "已轉發給 " + room?.name + room?.tail);

        return answer;
    }

    /// <summary>修改自己傳的一則字</summary>
    public PageData.Answer Edit(EditInput input, int accountId)
    {
        var text = string.Concat(input.text).ReplaceLineEndings("\n").Trim();
        var held = One(input.id);

        var reasons = new[]
        {
            (when: held == null, text: "找不到這一則訊息，可能已經刪了"),
            (when: held != null && held.mine != true, text: "只能修改自己傳的訊息"),
            (when: held != null && held.type != "text", text: "圖片、文件、帳密不能修改"),
            (when: text == string.Empty, text: "要打字"),
            (when: text.Length > TextMost, text: "訊息最多 4,000 個字"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message { type = "edit", message_id = held!.id, text = text }, null, accountId, "已儲存");
    }

    /// <summary>刪除自己傳的一則：直接刪，回傳的編號拿來在 10 秒內復原</summary>
    public PageData.Answer Delete(long? id, int accountId)
    {
        var held = One(id);

        var reasons = new[]
        {
            (when: held == null, text: "找不到這一則訊息，可能已經刪了"),
            (when: held != null && held.mine != true, text: "只能刪除自己傳的訊息"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message { type = "delete", message_id = held!.id }, null, accountId, "已刪除一則訊息");
    }

    /// <summary>復原刪除：把刪除那一列刪掉，那一則回到原本的位置</summary>
    public PageData.Answer Restore(long? id)
    {
        try
        {
            store.DeleteMessageList([.. new[] { id }.OfType<long>()]);
        }
        catch (PostgresException error) when (error.ConstraintName is { } name && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        return PageData.Answer.Success("已復原");
    }

    /// <summary>釘選、取消釘選一則：整個對話一起看到</summary>
    public PageData.Answer Pin(long? id, bool on, int accountId)
    {
        var held = One(id);

        var reasons = new[]
        {
            (when: held == null, text: "找不到這一則訊息，可能已經刪了"),
            (when: held != null && on && held.state == "pinned", text: "這一則已經釘選了"),
            (when: held != null && !on && held.state != "pinned", text: "這一則沒有釘選"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Write(reasons, () => new message { type = on ? "pin" : "unpin", message_id = held!.id }, null, accountId, on ? "已釘選" : "已取消釘選");
    }

    /// <summary>新訊息：勾一個人開跟他的對話，勾兩個人以上建群組；回傳要打開的對話</summary>
    public PageData.Answer Group(GroupInput input, int accountId)
    {
        var chosen = string.Concat(input.members).Split(' ', StringSplitOptions.RemoveEmptyEntries).Select(one => int.TryParse(one, out var number) ? number : 0)
            .Where(one => one != 0 && one != accountId).Distinct().ToList();
        var name = string.Concat(input.name).Trim();
        var people = Find([Is(nameof(vw_message.type), "room"), Is(nameof(vw_message.room_type), "one"), Is(nameof(vw_message.tail), string.Empty), Is(nameof(vw_message.closed_text), string.Empty)], nameof(vw_message.id), false)
            .Select(row => row.peer_id ?? 0).ToHashSet();

        var reasons = new[]
        {
            (when: chosen.Count == 0, text: "要勾一個人以上"),
            (when: chosen.Any(one => !people.Contains(one)), text: "勾的人裡有找不到的同事"),
            (when: chosen.Count + 1 > Limit, text: "群組最多 10 個人（自己算一個）"),
            (when: name.Length > NameMost, text: "群組名稱最多 30 個字"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count == 0 && chosen.Count == 1)
        {
            return PageData.Answer.Success("已開啟", "p" + chosen[0]);
        }

        var answer = Write(reasons, () => new message { type = "group", name = name, member_ids = [accountId, .. chosen] }, null, accountId, "已建立群組");

        return new[] { answer }.Where(one => one.kind == "success").Select(one => PageData.Answer.Success(one.message, "g" + one.id)).DefaultIfEmpty(answer).First();
    }

    /// <summary>建保險箱：瀏覽器用鑰匙推出金鑰、鎖住自己的 AD 送來；站台只存鹽和鎖住的內容，鑰匙不經過站台</summary>
    public PageData.Answer VaultCreate(VaultKeyInput input, int accountId)
    {
        var vault = OpenVault(accountId);
        var salt = Raw(input.salt);
        var iv = Raw(input.iv);
        var cipher = Raw(input.cipher);

        var reasons = new[]
        {
            (when: vault.owner == string.Empty, text: "找不到你的帳號"),
            (when: vault.key != null, text: "已經有保險箱了"),
            (when: salt.Length != 16 || iv.Length != 16 || cipher.Length == 0, text: "保險箱的內容不完整，重新整理再試一次"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Keep(reasons, () => new vault_entry { type = "key", owner_no = vault.owner, salt = salt, iterations = Rounds, rotate_days = RotateDays, iv = iv, cipher = cipher }, accountId, "已建立保險箱");
    }

    /// <summary>新增、編輯一組帳密：瀏覽器用金鑰鎖好的內容，新增是一列 item，編輯是一列 change</summary>
    public PageData.Answer VaultSave(VaultItemInput input, int accountId)
    {
        var vault = OpenVault(accountId);
        var iv = Raw(input.iv);
        var cipher = Raw(input.cipher);
        var editing = input.id is > 0;

        var reasons = new[]
        {
            (when: vault.key == null, text: "還沒有保險箱"),
            (when: editing && vault.items.All(one => one.id != input.id), text: "找不到這一組，可能已經刪了"),
            (when: iv.Length != 16 || cipher.Length == 0, text: "帳密的內容不完整，重新整理再試一次"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Keep(reasons, () => new vault_entry { type = editing ? "change" : "item", owner_no = vault.owner, item_id = editing ? input.id : null, iv = iv, cipher = cipher }, accountId, "已儲存");
    }

    /// <summary>刪除一組帳密：記一列 remove；回傳的編號拿來在 10 秒內復原</summary>
    public PageData.Answer VaultRemove(int? id, int accountId)
    {
        var vault = OpenVault(accountId);

        var reasons = new[]
        {
            (when: vault.items.All(one => one.id != id), text: "找不到這一組，可能已經刪了"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        return Keep(reasons, () => new vault_entry { type = "remove", owner_no = vault.owner, item_id = id }, accountId, "已刪除");
    }

    /// <summary>復原刪除的帳密：把 remove 那一列刪掉，那一組回到保險箱</summary>
    public PageData.Answer VaultRestore(int? id)
    {
        try
        {
            store.DeleteVaultEntryList([.. new[] { id }.OfType<int>()]);
        }
        catch (PostgresException error) when (error.ConstraintName is { } name && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        return PageData.Answer.Success("已復原");
    }

    #endregion

    #region 共用

    /// <summary>寫一列：有原因就不寫，寫的時候補上對話和做的人；資料庫擋下的照名稱換成給使用者看的字</summary>
    private PageData.Answer Write(List<string> reasons, Func<message> make, vw_message? room, int accountId, string done)
    {
        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        var row = make();
        row.account_id = accountId;
        row.room_id = room?.room_type == "group" ? room.id : row.room_id;
        row.member_ids = room?.room_type == "one" ? [.. new[] { accountId, room.peer_id ?? accountId }.Distinct().Order()] : row.member_ids ?? [];

        try
        {
            store.InsertMessageList([row]);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { ConstraintName: { } name } && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        return PageData.Answer.Success(done, row.id.ToString());
    }

    /// <summary>寫保險箱的一列：有原因就不寫，寫的時候補上做的人；資料庫擋下的照名稱換成給使用者看的字</summary>
    private PageData.Answer Keep(List<string> reasons, Func<vault_entry> make, int accountId, string done)
    {
        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        var row = make();
        row.account_id = accountId;

        try
        {
            store.InsertVaultEntryList([row]);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { ConstraintName: { } name } && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        return PageData.Answer.Success(done, row.id.ToString());
    }

    /// <summary>瀏覽器送來的 base64 換回位元組；不是 base64 的是空的</summary>
    private static byte[] Raw(string? text)
    {
        var bytes = new byte[string.Concat(text).Length];
        return Convert.TryFromBase64String(string.Concat(text), bytes, out var written) ? bytes[..written] : [];
    }

    /// <summary>要傳到的對話：看得到的那一個；跟一個人的要是同事或自己</summary>
    private vw_message? Target(string? room, int accountId) =>
        Find([Is(nameof(vw_message.type), "room"), Is(nameof(vw_message.room_key), string.Concat(room))], nameof(vw_message.id), false).FirstOrDefault();

    /// <summary>一則訊息現在的樣子：還沒刪的才找得到</summary>
    private vw_message? One(long? id) =>
        new[] { id }.OfType<long>().SelectMany(one => Find([Not(nameof(vw_message.type), "room"), Is(nameof(vw_message.id), one.ToString())], nameof(vw_message.id), false)).FirstOrDefault();

    /// <summary>一個對話的每一則：舊的在上</summary>
    private List<vw_message> Messages(string room) =>
        Find([Not(nameof(vw_message.type), "room"), Is(nameof(vw_message.room_key), room)], nameof(vw_message.id), false);

    /// <summary>照條件、排序讀 vw_message</summary>
    private List<vw_message> Find(List<PageQuery.Term> terms, string sort, bool desc, int take = Most) =>
        store.QueryMessageItems(new PageQuery.Search { terms = terms, sort = sort, desc = desc, take = take }).rows;

    /// <summary>條件：一樣</summary>
    private static PageQuery.Term Is(string field, string value) => new() { field = field, how = "is", value = value };

    /// <summary>條件：不一樣</summary>
    private static PageQuery.Term Not(string field, string value) => new() { field = field, how = "not", value = value };

    /// <summary>條件：包含</summary>
    private static PageQuery.Term Has(string field, string value) => new() { field = field, how = "has", value = value };

    /// <summary>清單、對話框的一列：頭像、名字（搜尋的字標出來）、第二行</summary>
    private static RoomRow Room(vw_message row, List<string> tokens, string now, string? peek) => new()
    {
        key = string.Concat(row.room_key),
        peer = row.peer_id ?? 0,
        group = row.room_type == "group",
        letter = string.Concat(row.letter),
        name = string.Concat(row.name),
        tail = string.Concat(row.tail),
        size = string.Concat(row.member_text),
        names = string.Concat(row.member_names),
        parts = Parts(string.Concat(row.name), tokens),
        peek = peek == null ? [] : Parts(peek, tokens),
        current = row.room_key == now,
        mark = string.Concat(row.mark),
    };

    /// <summary>一則訊息畫面上要的值</summary>
    private static MessageRow Message(vw_message row) => new()
    {
        id = row.id ?? 0,
        type = string.Concat(row.type),
        mine = row.mine == true,
        who = string.Concat(row.name),
        letter = string.Concat(row.letter),
        at = string.Concat(row.at_text),
        text = string.Concat(row.text),
        title = string.Concat(row.title),
        size = string.Concat(row.size_text),
        width = row.width ?? 0,
        height = row.height ?? 0,
        reply_name = string.Concat(row.reply_name),
        reply_text = string.Concat(row.reply_text),
        replied = row.reply_id != null,
        forwarded = row.forwarded == true,
        pinned = row.state == "pinned",
        word = string.Concat(row.word),
    };

    /// <summary>打的字：換成半形、小寫，用空白分開的每一段</summary>
    private static List<string> Asks(string? find) =>
        [.. Flat(string.Concat(find)).low.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)];

    /// <summary>比對用的字：一個字一個字換成半形、小寫；at 是比對用的每一個字來自原本的第幾個字</summary>
    private static (string low, List<int> at) Flat(string text)
    {
        var low = new StringBuilder();
        var at = new List<int>();

        text.EnumerateRunes().Select((rune, index) => (piece: rune.ToString().Normalize(NormalizationForm.FormKC).ToLowerInvariant(), index)).ToList()
            .ForEach(one => { low.Append(one.piece); at.AddRange(Enumerable.Repeat(one.index, one.piece.Length)); });

        return (low.ToString(), at);
    }

    /// <summary>把一段字切成符合的字和其他的字，畫面上把符合的標出來</summary>
    private static List<Part> Parts(string text, List<string> tokens)
    {
        var chars = text.EnumerateRunes().Select(rune => rune.ToString()).ToList();
        var (low, at) = Flat(text);
        var hit = new bool[chars.Count];

        tokens.Where(token => token.Length > 0).ToList().ForEach(token =>
            Enumerable.Range(0, Math.Max(0, low.Length - token.Length + 1)).Where(from => string.CompareOrdinal(low, from, token, 0, token.Length) == 0).ToList()
                .ForEach(from => Enumerable.Range(from, token.Length).ToList().ForEach(step => hit[at[step]] = true)));

        return chars.Select((one, index) => (one, hit: hit[index]))
            .Aggregate(new List<Part>(), (parts, one) =>
            {
                var last = parts.LastOrDefault();
                if (last != null && last.hit == one.hit) { last.text += one.one; } else { parts.Add(new Part { text = one.one, hit = one.hit }); }
                return parts;
            });
    }

    /// <summary>有那個字的那一行，從那個字前面 8 個字開始</summary>
    private static string Snip(string text, string ask)
    {
        var row = text.Split('\n').FirstOrDefault(one => Flat(one).low.Contains(ask, StringComparison.Ordinal)) ?? text.Split('\n')[0];
        var (low, at) = Flat(row);
        var index = low.IndexOf(ask, StringComparison.Ordinal);
        var from = Math.Max(0, (index < 0 ? 0 : at[index]) - 8);

        return (from > 0 ? "…" : string.Empty) + string.Concat(row.EnumerateRunes().Skip(from).Select(rune => rune.ToString()));
    }

    #endregion

    #region 模型

    /// <summary>頁面：一打開看哪一個對話</summary>
    public class Page
    {
        /// <summary>跟自己的對話</summary>
        public string me { get; set; } = string.Empty;

        /// <summary>有沒有保險箱：沒有時鑰匙那一欄是設定鑰匙</summary>
        public bool keyed { get; set; }
    }

    /// <summary>清單要的條件</summary>
    public class RoomsInput
    {
        /// <summary>搜尋打的字</summary>
        [StringLength(200)]
        public string? find { get; set; }

        /// <summary>顯示哪一種：all、one、group</summary>
        public string? kind { get; set; }

        /// <summary>中間正開著的對話</summary>
        public string? now { get; set; }
    }

    /// <summary>轉發、新訊息的對話框要的條件</summary>
    public class TargetsInput
    {
        /// <summary>搜尋打的字</summary>
        [StringLength(200)]
        public string? find { get; set; }

        /// <summary>1 是新訊息（只列同事）</summary>
        public string? people { get; set; }

        /// <summary>新訊息勾了的人，用空白隔開</summary>
        public string? chosen { get; set; }
    }

    /// <summary>文件工具要的條件</summary>
    public class FilesInput
    {
        /// <summary>哪一個對話</summary>
        public string? room { get; set; }

        /// <summary>搜尋打的字</summary>
        [StringLength(200)]
        public string? look { get; set; }

        /// <summary>點開哪一段：photo、file，空的是兩段都看</summary>
        public string? shelf { get; set; }
    }

    /// <summary>傳一則字</summary>
    public class SendInput
    {
        /// <summary>哪一個對話</summary>
        public string? room { get; set; }

        /// <summary>字</summary>
        public string? text { get; set; }

        /// <summary>回覆哪一則</summary>
        public long? reply { get; set; }
    }

    /// <summary>附上一個檔</summary>
    public class AttachInput
    {
        /// <summary>哪一個對話</summary>
        public string? room { get; set; }

        /// <summary>圖片原本的寬</summary>
        public int? width { get; set; }

        /// <summary>圖片原本的高</summary>
        public int? height { get; set; }

        /// <summary>回覆哪一則</summary>
        public long? reply { get; set; }
    }

    /// <summary>傳一組帳密</summary>
    public class CardInput
    {
        /// <summary>哪一個對話</summary>
        public string? room { get; set; }

        /// <summary>那一組的名稱</summary>
        [StringLength(255)]
        public string? name { get; set; }

        /// <summary>帳號</summary>
        [StringLength(500)]
        public string? user { get; set; }

        /// <summary>密碼</summary>
        [StringLength(1000)]
        public string? pass { get; set; }
    }

    /// <summary>轉發一則</summary>
    public class ForwardInput
    {
        /// <summary>哪一則</summary>
        public long? id { get; set; }

        /// <summary>轉到哪一個對話</summary>
        public string? room { get; set; }
    }

    /// <summary>修改一則</summary>
    public class EditInput
    {
        /// <summary>哪一則</summary>
        public long? id { get; set; }

        /// <summary>改成的字</summary>
        public string? text { get; set; }
    }

    /// <summary>新訊息</summary>
    public class GroupInput
    {
        /// <summary>勾的人的帳號編號，用空白隔開</summary>
        public string? members { get; set; }

        /// <summary>群組名稱</summary>
        public string? name { get; set; }
    }

    /// <summary>建保險箱：瀏覽器算好的，base64</summary>
    public class VaultKeyInput
    {
        /// <summary>鹽，16 位元組</summary>
        [StringLength(100)]
        public string? salt { get; set; }

        /// <summary>初始向量，16 位元組</summary>
        [StringLength(100)]
        public string? iv { get; set; }

        /// <summary>鎖住的 AD</summary>
        [StringLength(1000)]
        public string? cipher { get; set; }
    }

    /// <summary>新增、編輯一組帳密：瀏覽器鎖好的，base64</summary>
    public class VaultItemInput
    {
        /// <summary>編輯哪一組；新增是空的</summary>
        public int? id { get; set; }

        /// <summary>初始向量，16 位元組</summary>
        [StringLength(100)]
        public string? iv { get; set; }

        /// <summary>鎖住的 {name, url, username, password, note}</summary>
        [StringLength(20000)]
        public string? cipher { get; set; }
    }

    /// <summary>一個對話的版本</summary>
    public class Mark
    {
        /// <summary>哪一個對話</summary>
        public string room { get; set; } = string.Empty;

        /// <summary>版本</summary>
        public string mark { get; set; } = string.Empty;
    }

    /// <summary>一段字：符合搜尋的字標出來</summary>
    public class Part
    {
        /// <summary>字</summary>
        public string text { get; set; } = string.Empty;

        /// <summary>是不是符合的字</summary>
        public bool hit { get; set; }
    }

    /// <summary>一個對話</summary>
    public class RoomRow
    {
        /// <summary>哪一個對話：p 加帳號編號、g 加群組編號</summary>
        public string key { get; set; } = string.Empty;

        /// <summary>跟一個人的對話：那個人的帳號編號</summary>
        public int peer { get; set; }

        /// <summary>是不是群組</summary>
        public bool group { get; set; }

        /// <summary>頭像的字</summary>
        public string letter { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>名稱後面的字：（自己）</summary>
        public string tail { get; set; } = string.Empty;

        /// <summary>群組的「N 人」</summary>
        public string size { get; set; } = string.Empty;

        /// <summary>群組裡其他人的名字</summary>
        public string names { get; set; } = string.Empty;

        /// <summary>名稱，搜尋的字標出來</summary>
        public List<Part> parts { get; set; } = [];

        /// <summary>第二行：有搜尋的字的那一則</summary>
        public List<Part> peek { get; set; } = [];

        /// <summary>是不是中間正開著的</summary>
        public bool current { get; set; }

        /// <summary>新訊息：勾了</summary>
        public bool picked { get; set; }

        /// <summary>新訊息：到上限，不能再勾</summary>
        public bool off { get; set; }

        /// <summary>對話的版本：有人傳、改、刪、釘選就換</summary>
        public string mark { get; set; } = string.Empty;
    }

    /// <summary>清單、對話框的每一列</summary>
    public class RoomList
    {
        /// <summary>每一個對話</summary>
        public List<RoomRow> rows { get; set; } = [];

        /// <summary>沒有時寫的字</summary>
        public string blank { get; set; } = string.Empty;

        /// <summary>顯示哪一種</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>小字：全部對話、個人對話、群組對話</summary>
        public string name { get; set; } = string.Empty;
    }

    /// <summary>一則訊息</summary>
    public class MessageRow
    {
        /// <summary>編號</summary>
        public long id { get; set; }

        /// <summary>text、photo、file、card</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>是不是自己傳的</summary>
        public bool mine { get; set; }

        /// <summary>傳的人</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>頭像的字</summary>
        public string letter { get; set; } = string.Empty;

        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>字；帳密是帳號</summary>
        public string text { get; set; } = string.Empty;

        /// <summary>檔名；帳密的名稱</summary>
        public string title { get; set; } = string.Empty;

        /// <summary>檔案大小</summary>
        public string size { get; set; } = string.Empty;

        /// <summary>圖片的寬</summary>
        public int width { get; set; }

        /// <summary>圖片的高</summary>
        public int height { get; set; }

        /// <summary>是不是回覆</summary>
        public bool replied { get; set; }

        /// <summary>被回覆的人</summary>
        public string reply_name { get; set; } = string.Empty;

        /// <summary>被回覆的字</summary>
        public string reply_text { get; set; } = string.Empty;

        /// <summary>是不是轉發來的</summary>
        public bool forwarded { get; set; }

        /// <summary>是不是釘選了</summary>
        public bool pinned { get; set; }

        /// <summary>引用的字</summary>
        public string word { get; set; } = string.Empty;
    }

    /// <summary>中間的對話</summary>
    public class Talk
    {
        /// <summary>找不找得到這個對話</summary>
        public bool found { get; set; }

        /// <summary>對話</summary>
        public RoomRow room { get; set; } = new();

        /// <summary>每一則</summary>
        public List<MessageRow> rows { get; set; } = [];

        /// <summary>輸入框空的時候寫的字；不能再傳時寫原因</summary>
        public string hint { get; set; } = string.Empty;

        /// <summary>不能再傳：對方的帳號刪除、停用了</summary>
        public bool closed { get; set; }

        /// <summary>對話的版本：有人傳、改、刪、釘選就換</summary>
        public string mark { get; set; } = string.Empty;
    }

    /// <summary>釘選</summary>
    public class Pins
    {
        /// <summary>哪一個對話</summary>
        public string room { get; set; } = string.Empty;

        /// <summary>釘選的每一則</summary>
        public List<MessageRow> rows { get; set; } = [];
    }

    /// <summary>文件的一段</summary>
    public class Shelf
    {
        /// <summary>photo、file</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>圖片、文件</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>沒有時寫的字</summary>
        public string blank { get; set; } = string.Empty;

        /// <summary>每一個</summary>
        public List<MessageRow> rows { get; set; } = [];
    }

    /// <summary>文件</summary>
    public class Files
    {
        /// <summary>哪一個對話</summary>
        public string room { get; set; } = string.Empty;

        /// <summary>搜尋打的字</summary>
        public string look { get; set; } = string.Empty;

        /// <summary>點開哪一段</summary>
        public string shelf { get; set; } = string.Empty;

        /// <summary>每一段</summary>
        public List<Shelf> shelves { get; set; } = [];
    }

    /// <summary>一個檔</summary>
    public class FileData
    {
        /// <summary>內容</summary>
        public byte[] content { get; set; } = [];

        /// <summary>種類</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>檔名</summary>
        public string name { get; set; } = string.Empty;
    }

    /// <summary>傳來的帳密</summary>
    public class Secret
    {
        /// <summary>找不找得到</summary>
        public bool found { get; set; }

        /// <summary>帳號</summary>
        public string user { get; set; } = string.Empty;

        /// <summary>密碼</summary>
        public string secret { get; set; } = string.Empty;
    }

    /// <summary>保險箱：都是加密過的，base64</summary>
    public class Vault
    {
        /// <summary>主人的 AD：建保險箱時鎖起來當驗證字，打開時解出來要是它</summary>
        public string owner { get; set; } = string.Empty;

        /// <summary>推金鑰的回合數：建保險箱時用</summary>
        public int rounds { get; set; }

        /// <summary>主密碼那一列；還沒有保險箱是空的</summary>
        public VaultKey? key { get; set; }

        /// <summary>每一組帳密</summary>
        public List<VaultItem> items { get; set; } = [];
    }

    /// <summary>主密碼那一列</summary>
    public class VaultKey
    {
        /// <summary>鹽</summary>
        public string salt { get; set; } = string.Empty;

        /// <summary>回合數</summary>
        public int iterations { get; set; }

        /// <summary>初始向量</summary>
        public string iv { get; set; } = string.Empty;

        /// <summary>驗證字的亂碼</summary>
        public string cipher { get; set; } = string.Empty;
    }

    /// <summary>一組帳密的亂碼</summary>
    public class VaultItem
    {
        /// <summary>編號</summary>
        public int id { get; set; }

        /// <summary>初始向量</summary>
        public string iv { get; set; } = string.Empty;

        /// <summary>亂碼</summary>
        public string cipher { get; set; } = string.Empty;
    }

    #endregion
}

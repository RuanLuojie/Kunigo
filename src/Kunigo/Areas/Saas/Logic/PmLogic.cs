using System.ComponentModel.DataAnnotations;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Models.Service;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Vector;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>案件：PM 跟客戶確認、給樣品、給報價，跟開發的人來回；一張單一列，洽詢和訂單都在</summary>
/// <remarks>這一頁照公版：查一頁、給客戶、客戶已確認、報價已給客戶、追進度、紀錄；面板下面一半是跟開發的對話、樣品、需求三個分頁。
/// 案件是服務單的一列；放上來的一個樣品、給了樣品、給報價、對話的一則、對話裡的檔、需求的一行、誰看到哪一則，都是 pm 裡的一列，只增不改。
/// 客戶的網址、客戶的確認是 design 的列。走到哪一步、開發進度、有沒有需求由 vw_pm 算。需求是對話裡最新的那一個 PLAN.md 拆成的一行一行；問一句時站台把那一句轉成向量，由資料庫的 pm.need_find 挑出相關的原文。</remarks>
public class PmLogic(PmStore store, DesignStore designs, ChangeStore changes, AuditStore audit, VectorStore vectors, VectorEncoder encoder)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "pm";

    #region 案件

    /// <summary>查一頁資料：照查詢區填的條件、表頭點的排序，只拿畫面上那一頁；沒指定排序時最近有動靜的在上面</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_pm> List(PageData.Find find)
    {
        // 條件：每一張洽詢和訂單，加上查詢區填的
        var found = store.QueryPmItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_pm.type), "case"), .. PageData.Terms(find)],
            sort = find.sort ?? nameof(vw_pm.last_text),
            desc = find.sort == null || find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new PageData.Sheet<vw_pm> { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>查紀錄：案件的紀錄，新的在上面，只拿一頁</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet Log(PageData.LogFind find) =>
        PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, find)));

    /// <summary>對一張單做一件事：給客戶、客戶已確認、報價已給客戶、追進度、退回上一階段、取消這張單、復原退回和取消、停用和重新產生客戶的網址</summary>
    /// <param name="input">哪一張、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(PageData.ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 那一張單；這個動作要走到哪一步的單才能做
        var row = store.QueryPmItem("case", input.id);
        var stages = new Dictionary<string, string> { ["ready"] = "樣品好了", ["sample"] = "已給樣品", ["agreed"] = "客戶確認了", ["order"] = "訂單" };
        var need = new Dictionary<string, string> { ["sample"] = "ready", ["agree"] = "sample", ["quote"] = "agreed", ["chase"] = "order" }.GetValueOrDefault(input.action);
        var link = input.action is "stop" or "renew";
        var turn = input.action is "back" or "cancel" or "restore";
        var back = new Dictionary<string, string> { ["quoted"] = "agreed", ["agreed"] = "sample", ["sample"] = "ready", ["ready"] = row?.given == true ? "sample" : "confirm", ["cancelled"] = "" }.GetValueOrDefault(row?.stage ?? "");

        // 做不成的原因
        var reasons = new[]
        {
            (when: need == null && !link && !turn, text: "沒有這個動作"),
            (when: row == null, text: "這個案件已經不存在，重新整理後再看"),
            (when: need != null && row != null && row.stage != need, text: $"階段是「{stages.GetValueOrDefault(need ?? "")}」的案件才能做這個動作"),
            (when: link && row != null && row.given != true, text: "樣品還沒給客戶，還沒有網址"),
            (when: input.action == "back" && row != null && back == null, text: "確認中、訂單的案件不能退回上一階段"),
            (when: input.action == "cancel" && row?.stage == "cancelled", text: "這張單已經取消了"),
            (when: input.action == "restore" && row != null && row.undo != true, text: "超過 10 秒，無法復原"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 客戶的網址和確認：給客戶時還沒有網址就產生、重新產生是新的、停用；客戶已確認記下聯絡人確認了給的那一版
        var book = designs.QueryDesignItem("book", input.id);
        var fresh = input.action == "renew" || (input.action == "sample" && book?.key == null);
        designs.InsertDesignList([.. new[]
            {
                (on: fresh, row: new design { type = "link", key = Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(16)) }),
                (on: input.action == "stop", row: new design { type = "stop" }),
                (on: input.action == "agree", row: new design { type = "agree", version = row!.version, name = new[] { row.contact, row.customer }.FirstOrDefault(one => !string.IsNullOrEmpty(one)) }),
            }
            .Where(one => one.on)
            .Select(one =>
            {
                one.row.request_id = int.Parse(row.id!);
                one.row.actor_no = actorNo;
                return one.row;
            })]);

        // 寫一列：給了樣品、給了報價、退回上一階段（已取消的是退回取消前）、取消這張單；追進度是對話的一則；復原是把最近一次退回、取消那一列刪掉
        store.InsertPmList([.. new[] { input.action }.Where(one => one is "sample" or "quote" or "chase" or "back" or "cancel").Select(_ => new pm
        {
            type = input.action switch { "chase" => "chat", "back" when back == "" => "resume", _ => input.action },
            request_id = int.Parse(row!.id!),
            customer_id = row.customer_id,
            actor_no = actorNo,
            body = input.action switch { "chase" => "客戶在問進度，現在做到哪裡？", "back" when back != "" => back, _ => null },
        })]);
        store.DeletePmList([.. new[] { row!.removed_id.GetValueOrDefault() }.Where(_ => input.action == "restore")]);

        // 記一筆紀錄
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, string.Concat(row.no), string.Concat(row.subject), input.action, [])], cancellationToken);

        // 給到第幾版、報價單編號由資料庫接，寫好再讀回來
        var now = store.QueryPmItem("case", input.id);

        return PageData.Answer.Success(new Dictionary<string, string>
        {
            ["sample"] = $"第 {now?.version} 版可以看了，把網址傳給 {now?.contact}",
            ["agree"] = $"已記下 {row.contact} 確認了第 {row.version} 版",
            ["stop"] = "已停用網址",
            ["renew"] = "已產生新的網址",
            ["quote"] = $"已記下報價給了 {row.customer}，編號 {now?.quote_no}",
            ["chase"] = $"已在開發對話裡追 {row.no} 的進度",
            ["back"] = $"{row.no} 退回「{now?.stage_text}」",
            ["cancel"] = $"已取消 {row.no}",
            ["restore"] = $"已復原 {row.no}，現在是「{now?.stage_text}」",
        }[input.action], row.id, row.subject);
    }

    #endregion

    #region 跟開發的對話

    /// <summary>一個案件跟開發的對話：送來字或檔案就接成一則（一次選的檔在同一則）；回這個案件的每一則，舊的在前。沒送東西只回現有的</summary>
    /// <param name="input">哪一張單、說的話</param>
    /// <param name="files">這一則附的檔</param>
    /// <param name="actorNo">誰說的：人員的 AD</param>
    /// <param name="accountId">誰在看：登入那一位的帳號編號；看到哪一則記在他的名下</param>
    public Chat Talk(ChatInput input, IReadOnlyList<Upload> files, string actorNo, int accountId)
    {
        // 那一張單；說的話最多 2000 個字
        var row = store.QueryPmItem("case", input.id.ToString());
        var text = (input.text ?? "").Trim();
        text = text[..Math.Min(text.Length, 2000)];
        var said = row != null && (text != "" || files.Count > 0);

        // 寫這一則
        var turn = new pm { type = "chat", request_id = input.id, customer_id = row?.customer_id, actor_no = actorNo, body = text };
        store.InsertPmList(said ? [turn] : []);

        // 寫這一則附的每一個檔：檔名、種類、大小、內容
        var kept = files.Select(one => new pm
        {
            type = "file",
            request_id = input.id,
            customer_id = row?.customer_id,
            parent_id = turn.id,
            actor_no = actorNo,
            name = one.name[..Math.Min(one.name.Length, 255)],
            content_type = one.type[..Math.Min(one.type.Length, 100)],
            size = one.content.Length,
            content = one.content,
        }).ToList();
        store.InsertPmList(said ? kept : []);

        // 附的檔裡有 PLAN.md：拆成一段一段（空行隔開，第一行是「名稱：目的」，其他每行一條），一行寫一列需求；第 0 行是目的
        var needs = kept.Where(one => said && one.name!.Equals("PLAN.md", StringComparison.OrdinalIgnoreCase)).TakeLast(1)
            .SelectMany(file => Encoding.UTF8.GetString(file.content!).Replace("\r", "").Split("\n\n")
                .Select(block => block.Split('\n').Select(line => line.Trim()).Where(line => line != "").ToList())
                .Where(lines => lines.Count > 0)
                .SelectMany(lines =>
                {
                    var cut = lines[0].IndexOf('：');
                    var name = cut < 0 ? lines[0] : lines[0][..cut];
                    var purpose = cut < 0 ? "" : lines[0][(cut + 1)..];

                    return new[] { purpose }.Concat(lines.Skip(1).Select(line => line.StartsWith('-') ? line[1..].TrimStart() : line))
                        .Select((line, at) => new pm { type = "need", request_id = input.id, customer_id = row?.customer_id, parent_id = file.id, actor_no = actorNo, name = name[..Math.Min(name.Length, 255)], size = at, body = line });
                }))
            .ToList();
        store.InsertPmList(needs);

        // 有新的需求：叫醒背景把每一行轉成向量
        needs.Take(1).ToList().ForEach(_ => vectors.NotifyEmbeddingQueued());

        // 這個案件的每一則，舊的在前
        var turns = store.QueryPmItems(new PageQuery.Search { terms = [Is(nameof(vw_pm.type), "chat"), Is(nameof(vw_pm.case_id), input.id.ToString())], sort = nameof(vw_pm.created_at), take = 1000 }).rows;

        // 有還沒看過的：記下看到最後這一則
        var now = store.QueryPmItem("case", input.id.ToString());
        store.InsertPmList([.. turns.TakeLast(1).Where(_ => now?.fresh > 0).Select(one => new pm
        {
            type = "seen",
            request_id = input.id,
            customer_id = now!.customer_id,
            parent_id = long.Parse(one.id!),
            actor_no = actorNo,
            account_id = accountId,
        })]);

        return new Chat
        {
            turns = [.. turns.Select(one => new Turn
            {
                letter = string.Concat(one.letter),
                who = string.Concat(one.who),
                at = string.Concat(one.at_text),
                text = string.Concat(one.body),
                pictures = JsonSerializer.Deserialize<List<Kept>>(one.pictures ?? "[]")!,
                files = JsonSerializer.Deserialize<List<Kept>>(one.files ?? "[]")!,
            })],
            some = turns.Count > 0,
            empty = "還沒有對話；PM 在下面寫簡易需求",
            fresh = Unread(),
            stage = string.Concat(now?.stage),
        };
    }

    /// <summary>功能選單的「案件」右邊的數字：對話裡有他還沒看過的案件有幾個；沒有是空字串</summary>
    public string Unread() =>
        new[] { store.QueryPmItem("fresh", "0")?.fresh ?? 0 }.Where(one => one > 0).Select(one => one.ToString()).FirstOrDefault("");

    /// <summary>對話裡的一個檔、一個樣品，或客戶在樣品附的檔（編號前面有 note-）：檔名、種類、內容；沒有是空的</summary>
    /// <param name="id">那個檔的編號</param>
    public Upload? File(string id)
    {
        var note = id.StartsWith("note-", StringComparison.Ordinal);
        var kept = note ? null : store.QueryPmItem("file", id) ?? store.QueryPmItem("sample_put", id);
        var sent = note ? designs.QueryDesignItem("file", id["note-".Length..]) : null;

        return new[]
            {
                kept == null ? null : new Upload { name = string.Concat(kept.name), type = string.Concat(kept.content_type), content = kept.content ?? [] },
                sent == null ? null : new Upload { name = string.Concat(sent.name), type = string.Concat(sent.content_type), content = sent.content ?? [] },
            }
            .FirstOrDefault(one => one != null);
    }

    #endregion

    #region 樣品

    /// <summary>一個案件的樣品：送來檔案或網址就放上去，一次放上來的是同一版，在跟開發的對話裡也寫一則；回這個案件的每一版（新的在前）和客戶的網址。沒送東西只回現有的</summary>
    /// <param name="input">哪一張單、樣品的網址</param>
    /// <param name="files">放上來的檔</param>
    /// <param name="actorNo">誰放的：人員的 AD</param>
    /// <param name="design">Design 那一頁的整個網址</param>
    public Samples Put(SampleInput input, IReadOnlyList<Upload> files, string actorNo, string design)
    {
        // 那一張單；網址要是 http、https 開頭的整個網址，不是的不放
        var row = store.QueryPmItem("case", input.id.ToString());
        var url = new[] { (input.url ?? "").Trim() }.Where(one => Uri.TryCreate(one, UriKind.Absolute, out var parsed) && (parsed.Scheme == Uri.UriSchemeHttps || parsed.Scheme == Uri.UriSchemeHttp)).ToList();
        var names = files.Select(one => one.name[..Math.Min(one.name.Length, 255)]).Concat(url).ToList();
        var putting = row != null && names.Count > 0;

        // 在跟開發的對話裡寫一則：放了什麼；PM 在清單的開發進度就看得到
        var turn = new pm { type = "chat", request_id = input.id, customer_id = row?.customer_id, actor_no = actorNo, body = "放了樣品：" + string.Join("、", names) };
        store.InsertPmList(putting ? [turn] : []);

        // 放上去：一個檔一列，網址一列
        store.InsertPmList(putting
            ? [
                .. files.Select((one, at) => new pm { type = "sample_put", request_id = input.id, customer_id = row!.customer_id, parent_id = turn.id, actor_no = actorNo, name = names[at], content_type = one.type[..Math.Min(one.type.Length, 100)], size = one.content.Length, content = one.content }),
                .. url.Select(one => new pm { type = "sample_put", request_id = input.id, customer_id = row!.customer_id, parent_id = turn.id, actor_no = actorNo, name = one, body = one }),
            ]
            : []);

        // 這個案件的每一版，新的在前；客戶現在的網址
        var puts = store.QueryPmItems(new PageQuery.Search { terms = [Is(nameof(vw_pm.type), "version"), Is(nameof(vw_pm.case_id), input.id.ToString())], sort = nameof(vw_pm.version), desc = true, take = 1000 }).rows;
        var key = designs.QueryDesignItem("book", input.id.ToString())?.key;

        return new Samples
        {
            rows = [.. puts.Select(one => new Piece
            {
                name = string.Concat(one.name),
                who = string.Concat(one.who),
                at = string.Concat(one.at_text),
                no = one.version.GetValueOrDefault(),
                files = JsonSerializer.Deserialize<List<Kept>>(one.files ?? "[]")!,
                open = $"{design}?case={input.id}&v={one.version}",
            })],
            link = new Address { given = row?.given == true, on = key != null, url = key == null ? "停用了，客戶打不開" : $"{design}?key={key}" },
            some = puts.Count > 0,
            empty = "還沒有樣品；程式設計師做好會放在這裡",
        };
    }

    #endregion

    #region 需求

    /// <summary>一個案件的需求聊天框：送來一句就從這個案件現在這一份需求裡找出相關的那幾行，記成一次問答；回這個案件問過的每一次，舊的在前。沒送東西只回現有的</summary>
    /// <param name="input">哪一張單、問的那一句</param>
    /// <param name="actorNo">誰問的：人員的 AD</param>
    public Need Ask(NeedInput input, string actorNo)
    {
        // 那一張單；問的那一句最多 200 個字；還沒有需求的案件不能問
        var row = store.QueryPmItem("case", input.id.ToString());
        var said = (input.ask ?? "").Trim();
        said = said[..Math.Min(said.Length, 200)];
        var asking = row?.plan == true && said != "";

        // 現在這一份需求整理好幾行；問了就找：那一句的向量由站台轉，找和挑由資料庫的 pm.need_find
        var need = JsonSerializer.Deserialize<NeedFound>(row?.plan == true
            ? store.FindNeed(row.plan_id.GetValueOrDefault(), asking ? said : "", asking ? "[" + string.Join(",", encoder.Encode("query", said).ToArray().Select(number => number.ToString("R", CultureInfo.InvariantCulture))) + "]" : null, encoder.Model)
            : "{}")!;

        // 記一次問答：問的那一句、找到的那幾段；需求還沒整理好、沒找的，找到的那一欄是空的
        store.InsertPmList([.. new[] { said }.Where(_ => asking).Select(_ => new pm
        {
            type = "ask",
            request_id = input.id,
            customer_id = row!.customer_id,
            actor_no = actorNo,
            body = said,
            found = need.found?.GetRawText(),
        })]);

        // 這個案件問過的每一次，舊的在前
        var turns = store.QueryPmItems(new PageQuery.Search { terms = [Is(nameof(vw_pm.type), "ask"), Is(nameof(vw_pm.case_id), input.id.ToString())], sort = nameof(vw_pm.created_at), take = 1000 }).rows;

        return new Need
        {
            turns = [.. turns.Select(one => new Asked
            {
                letter = string.Concat(one.letter),
                who = string.Concat(one.who),
                at = string.Concat(one.at_text),
                said = string.Concat(one.body),
                found = string.Concat(one.found_say),
                rows = JsonSerializer.Deserialize<List<Block>>(one.found ?? "[]")!,
            })],
            some = turns.Count > 0,
            empty = row?.plan == true ? "還沒有問過；在下面打客戶問的事" : "這個案件還沒有需求；程式設計師按「放 PLAN」放上來",
            open = row?.plan == true && need.ready == need.total,
            hint = row?.plan != true ? "先放 PLAN，才能問" : need.ready < need.total ? $"需求整理中 {need.ready}／{need.total} 行，好了才能問" : "客戶問的事，例：什麼時候可以上線",
        };
    }

    #endregion

    #region 機械動作

    /// <summary>一個「一樣」的條件</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">比什麼</param>
    private static PageQuery.Term Is(string field, string value) =>
        new() { field = field, how = "is", value = value };

    #endregion

    #region 模型

    /// <summary>對話送來的</summary>
    public class ChatInput
    {
        /// <summary>哪一張單的編號</summary>
        public int id { get; set; }

        /// <summary>說的話；只要現有的對話時是空的</summary>
        [StringLength(2000)]
        public string? text { get; set; }
    }

    /// <summary>一個檔：送上來的，或要下載的</summary>
    public class Upload
    {
        /// <summary>檔名</summary>
        [StringLength(255)]
        public string name { get; set; } = string.Empty;

        /// <summary>檔案的種類</summary>
        [StringLength(100)]
        public string type { get; set; } = string.Empty;

        /// <summary>檔案的內容</summary>
        public byte[] content { get; set; } = [];
    }

    /// <summary>一個案件跟開發的對話</summary>
    public class Chat
    {
        /// <summary>每一則，舊的在前</summary>
        public List<Turn> turns { get; set; } = [];

        /// <summary>有沒有對話</summary>
        public bool some { get; set; }

        /// <summary>還沒有對話時寫的那一行</summary>
        public string empty { get; set; } = string.Empty;

        /// <summary>功能選單的「案件」右邊的數字；沒有是空字串</summary>
        public string fresh { get; set; } = string.Empty;

        /// <summary>這個案件走到哪一步；開著的面板照它知道要不要換</summary>
        public string stage { get; set; } = string.Empty;
    }

    /// <summary>對話的一則</summary>
    public class Turn
    {
        /// <summary>頭像上的字：姓名的第一個字</summary>
        public string letter { get; set; } = string.Empty;

        /// <summary>誰說的：姓名</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>說的話</summary>
        public string text { get; set; } = string.Empty;

        /// <summary>這一則附的圖片</summary>
        public List<Kept> pictures { get; set; } = [];

        /// <summary>這一則附的其他檔</summary>
        public List<Kept> files { get; set; } = [];
    }

    /// <summary>放樣品送來的</summary>
    public class SampleInput
    {
        /// <summary>哪一張單的編號</summary>
        public int id { get; set; }

        /// <summary>樣品的網址；放檔案、只要現有的樣品時是空的</summary>
        [StringLength(255)]
        public string? url { get; set; }
    }

    /// <summary>一個案件的樣品</summary>
    public class Samples
    {
        /// <summary>客戶的網址</summary>
        public Address link { get; set; } = new();

        /// <summary>每一版，新的在前</summary>
        public List<Piece> rows { get; set; } = [];

        /// <summary>有沒有樣品</summary>
        public bool some { get; set; }

        /// <summary>還沒有樣品時寫的那一行</summary>
        public string empty { get; set; } = string.Empty;
    }

    /// <summary>客戶的網址</summary>
    public class Address
    {
        /// <summary>給過客戶沒有</summary>
        public bool given { get; set; }

        /// <summary>打得開沒有；停用了的不是</summary>
        public bool on { get; set; }

        /// <summary>整個網址；停用了寫停用了</summary>
        public string url { get; set; } = string.Empty;
    }

    /// <summary>一版樣品：一次放上來的檔案、網址</summary>
    public class Piece
    {
        /// <summary>第幾版</summary>
        public int no { get; set; }

        /// <summary>每一個檔名、網址，用頓號隔開</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>誰放的：姓名</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>什麼時候放的</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>每一個檔；只有網址的沒有</summary>
        public List<Kept> files { get; set; } = [];

        /// <summary>在 Design 那一頁看這一版的網址</summary>
        public string open { get; set; } = string.Empty;
    }

    /// <summary>需求聊天框送來的</summary>
    public class NeedInput
    {
        /// <summary>哪一張單的編號</summary>
        public int id { get; set; }

        /// <summary>問的那一句；只要問過的每一次時是空的</summary>
        [StringLength(200)]
        public string? ask { get; set; }
    }

    /// <summary>一個案件問過的需求</summary>
    public class Need
    {
        /// <summary>每一次問答，舊的在前</summary>
        public List<Asked> turns { get; set; } = [];

        /// <summary>有沒有問過</summary>
        public bool some { get; set; }

        /// <summary>還沒問過時寫的那一行</summary>
        public string empty { get; set; } = string.Empty;

        /// <summary>能不能問：有需求、每一行都整理好了</summary>
        public bool open { get; set; }

        /// <summary>輸入框裡的提示字：還沒有需求、整理中幾行、能問時的例子</summary>
        public string hint { get; set; } = string.Empty;
    }

    /// <summary>需求查詢回的（pm.need_find）</summary>
    public class NeedFound
    {
        /// <summary>全部幾行</summary>
        public int total { get; set; }

        /// <summary>用現在的模型整理好幾行</summary>
        public int ready { get; set; }

        /// <summary>找到的那幾段；沒問、還沒整理好是空的</summary>
        public JsonElement? found { get; set; }
    }

    /// <summary>一次問答</summary>
    public class Asked
    {
        /// <summary>頭像上的字：姓名的第一個字</summary>
        public string letter { get; set; } = string.Empty;

        /// <summary>誰問的：姓名</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>問的那一句</summary>
        public string said { get; set; } = string.Empty;

        /// <summary>找到幾段寫成的字</summary>
        public string found { get; set; } = string.Empty;

        /// <summary>找到的那幾段需求</summary>
        public List<Block> rows { get; set; } = [];
    }

    /// <summary>需求的一段</summary>
    public class Block
    {
        /// <summary>這一段的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>這一段的目的</summary>
        public string purpose { get; set; } = string.Empty;

        /// <summary>相關的那幾條</summary>
        public List<Line> lines { get; set; } = [];
    }

    /// <summary>需求的一條</summary>
    public class Line
    {
        /// <summary>這一條的原文</summary>
        public string text { get; set; } = string.Empty;
    }

    /// <summary>對話裡留著的一個檔</summary>
    public class Kept
    {
        /// <summary>下載用的編號；客戶在樣品附的前面有 note-</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>檔名</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>大小寫成的字</summary>
        public string size { get; set; } = string.Empty;
    }

    #endregion
}

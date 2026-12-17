using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Models.Edge;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>註冊用信箱：管理員在子網域上開一個收信位址交給同事，拿去外面的網站註冊、收驗證信</summary>
/// <remarks>這一頁照公版：查一頁、儲存、刪除和復原、紀錄。這裡只寫「開了一個」「改了使用人、用途」「刪了一個」；
/// 轉寄規則由 Kunigo.EdgeJob 照資料庫算好的交給 Cloudflare，清單上的狀態是資料庫從 Cloudflare 的回覆算的。
/// 刪除寫一列刪除，10 秒內把那一列刪掉就是復原；過了 10 秒 Kunigo.EdgeJob 才把轉寄規則從 Cloudflare 刪掉。</remarks>
public partial class TestMailLogic(TestMailStore store, SettingsStore settings, ChangeStore changes, AuditStore audit)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "mailbox";

    #region 註冊用信箱

    /// <summary>下拉選單要列的：使用人（每一個辦好的人員）、網域（用監控台設定裡 Cloudflare 的權杖讀回來）</summary>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<Options> Open(CancellationToken cancellationToken)
    {
        // 能拿註冊用信箱的人，照姓名排
        var people = People();

        // Cloudflare 上的網域
        var zones = await ReadZones(cancellationToken);

        return new Options
        {
            people = [.. people.Select(row => new Option { value = string.Concat(row.employee_no), label = string.Concat(row.name), hint = string.Concat(row.email) })],
            zones = [.. zones.Select(zone => new Option { value = zone, label = zone })],
        };
    }

    /// <summary>查一頁資料：照查詢區填的條件、表頭點的排序，只拿畫面上那一頁；沒指定排序時新的在上面</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_mailbox> List(PageData.Find find)
    {
        // 條件：現在有的註冊用信箱，加上查詢區填的
        var found = store.QueryMailboxItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_mailbox.type), "mailbox"), .. PageData.Terms(find)],
            sort = find.sort ?? nameof(vw_mailbox.created_at),
            desc = find.sort == null || find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new PageData.Sheet<vw_mailbox> { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>查紀錄：註冊用信箱的紀錄，新的在上面，只拿一頁</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet Log(PageData.LogFind find) =>
        PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, find)));

    /// <summary>儲存：新增一個、修改一個，或一次改很多個；有任何一個寫不成就全部不寫，回原因</summary>
    /// <param name="input">要寫的每一筆（編號是 0 的是新增；沒送上來的欄位維持原值）</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Save(SaveInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 能拿的人；有新增的才問 Cloudflare 上有哪些網域
        var people = People();
        var adding = input.rows.Any(row => Key(row.id) == Guid.Empty);
        var zones = adding ? await ReadZones(cancellationToken) : [];

        // 每一筆：現在的樣子（新增的沒有）、存好之後的樣子
        var drafts = input.rows.Select(row =>
        {
            var held = new[] { Key(row.id) }.Where(id => id != Guid.Empty).Select(store.QueryMailboxItem).FirstOrDefault();
            var name = string.Concat(row.local_part).Trim();
            var sub = string.Concat(row.sub).Trim();
            var zone = string.Concat(row.zone).Trim();
            var fresh = Key(row.id) == Guid.Empty;

            return new Draft
            {
                fresh = fresh,
                held = held,
                name = name,
                sub = sub,
                zone = zone,
                email = fresh ? $"{name}@{sub}.{zone}" : string.Concat(held?.email),
                who = (row.employee_no ?? held?.employee_no ?? "").Trim(),
                note = (row.note ?? held?.note ?? "").Trim(),
            };
        }).ToList();

        // 寫不成的原因
        var reasons = drafts.SelectMany(one => new[]
        {
            (when: !one.fresh && one.held is not { type: "mailbox" }, text: "這個信箱已經不存在，重新整理後再看"),
            (when: one.fresh && !NameRule().IsMatch(one.name), text: "信箱名稱要 1–64 個小寫英文字母、數字、點、減號"),
            (when: one.fresh && !SubRule().IsMatch(one.sub), text: "子網域要 1–63 個小寫英文字母、數字、減號"),
            (when: one.fresh && !zones.Contains(one.zone), text: "要選網域"),
            (when: !people.Any(row => row.employee_no == one.who), text: "要選使用人"),
            (when: one.note.Length is 0 or > 100, text: "用途要 1–100 個字"),
            (when: one.fresh && store.QueryMailboxItems(new PageQuery.Search { terms = [Is(nameof(vw_mailbox.email), one.email), new PageQuery.Term { field = nameof(vw_mailbox.type), how = "not", value = "person" }], take = 1 }).total > 0,
                text: "這個信箱已經有人用了"),
        }).Where(one => one.when).Select(one => one.text).Distinct().ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫：新增的寫一列「開了」；修改的把那一列的使用人、用途換掉；使用人、用途都跟原本一樣的不寫
        var touched = drafts.Where(one => one.fresh || one.who != one.held!.employee_no || one.note != string.Concat(one.held.note)).ToList();
        var rows = touched.Select(one => new address
        {
            id = one.held?.id ?? Guid.Empty,
            type = "mailbox",
            domain = one.fresh ? $"{one.sub}.{one.zone}" : one.held!.domain!,
            local_part = one.fresh ? one.name : one.held!.local_part,
            employee_no = one.who,
            note = one.note,
            actor_no = actorNo,
        }).ToList();
        store.InsertAddressList(rows);

        // 每一筆記一筆紀錄：新增，或改了哪些欄位
        var named = (string no) => string.Concat(people.FirstOrDefault(row => row.employee_no == no)?.name);
        await audit.InsertEventLogListAsync([.. touched.Zip(rows, (one, row) => PageData.ChangeRow(PageKey, actorNo, row.id.ToString(), one.email, one.fresh ? "create" : "update",
            one.fresh ? [] :
            [
                new PageData.Change { name = "使用人", from = string.Concat(one.held!.name), to = named(one.who) },
                new PageData.Change { name = "用途", from = string.Concat(one.held!.note), to = one.note },
            ]))], cancellationToken);

        return PageData.Answer.Success("已儲存", rows.Select(row => row.id).Concat(drafts.Select(one => one.held?.id ?? Guid.Empty)).First().ToString(), drafts[0].email);
    }

    /// <summary>對一個註冊用信箱做一件事：刪除（寫一列「刪了」，10 秒內可以復原）、復原（把「刪了」那一列刪掉）</summary>
    /// <param name="input">哪一個、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(PageData.ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 現在有的那一個；剛刪掉、還能復原的那一列
        var id = Key(input.id);
        var row = store.QueryMailboxItem(id);
        var removed = store.QueryMailboxItems(new PageQuery.Search { terms = [Is(nameof(vw_mailbox.type), "removed"), Is(nameof(vw_mailbox.box_id), id.ToString())], take = 1 }).rows.FirstOrDefault();

        // 做不成的原因
        var reasons = new[]
        {
            (when: input.action is not ("delete" or "restore"), text: "沒有這個動作"),
            (when: input.action == "delete" && row is not { type: "mailbox" }, text: "這個信箱已經不存在，重新整理後再看"),
            (when: input.action == "restore" && removed == null, text: "超過 10 秒，無法復原；要用就重新建立"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 刪除：寫一列「刪了」；復原：把「刪了」那一列刪掉
        var email = string.Concat((row ?? removed)!.email);
        new[] { row }.Where(_ => input.action == "delete").ToList().ForEach(one =>
            store.InsertAddressList([new address { type = "mailbox_delete", domain = one!.domain!, local_part = one.local_part, employee_no = one.employee_no, note = one.note, actor_no = actorNo }]));
        new[] { removed }.Where(_ => input.action == "restore").ToList().ForEach(one =>
            store.DeleteAddressList([one!.id.GetValueOrDefault()]));

        // 記一筆紀錄
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, id.ToString(), email, input.action, [])], cancellationToken);

        return PageData.Answer.Success(new Dictionary<string, string> { ["delete"] = "已刪除 ", ["restore"] = "已復原 " }[input.action] + email, id.ToString(), email);
    }

    #endregion

    #region 機械動作

    /// <summary>能拿註冊用信箱的人：每一個辦好、有本人信箱的人員，照姓名排</summary>
    private List<vw_mailbox> People() =>
        store.QueryMailboxItems(new PageQuery.Search { terms = [Is(nameof(vw_mailbox.type), "person")], sort = nameof(vw_mailbox.name), take = 10000 }).rows;

    /// <summary>一個「一樣」的條件</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">比什麼</param>
    private static PageQuery.Term Is(string field, string value) =>
        new() { field = field, how = "is", value = value };

    /// <summary>畫面送來的編號換成識別碼；新增的（0）、看不懂的是空的識別碼</summary>
    /// <param name="id">畫面送來的編號</param>
    private static Guid Key(JsonElement id) =>
        Key(id.ValueKind == JsonValueKind.String ? id.GetString() : null);

    /// <summary>一段字換成識別碼；看不懂的是空的識別碼</summary>
    /// <param name="id">識別碼的字</param>
    private static Guid Key(string? id) =>
        Guid.TryParse(id, out var key) ? key : Guid.Empty;

    /// <summary>Cloudflare 上的網域：用監控台設定裡存好的權杖讀；還沒連接（沒有權杖、停用、讀不到）是空的</summary>
    /// <param name="cancellationToken">請求取消</param>
    private async Task<List<string>> ReadZones(CancellationToken cancellationToken)
    {
        // 監控台設定裡 Cloudflare 那一列
        var now = settings.QueryEdgeConnections().FirstOrDefault(row => row.type == "cloudflare" && row.is_active == true && !string.IsNullOrEmpty(row.secret));
        var api = new[] { now?.url }.Where(url => !string.IsNullOrWhiteSpace(url)).Select(url => url!).DefaultIfEmpty(SettingsStore.CloudflareApi).First();

        // 還沒連接：不問 Cloudflare
        var zones = now is null ? null : await settings.QueryCloudflare(api, now.secret!, "/zones?per_page=50", cancellationToken);

        return [.. (zones?["result"] as JsonArray ?? []).Select(one => one?["name"]?.GetValue<string>()).Where(name => !string.IsNullOrEmpty(name)).Select(name => name!).Order()];
    }

    /// <summary>信箱名稱：1–64 個小寫英文字母、數字、點、減號，頭尾不是點</summary>
    [GeneratedRegex("^[a-z0-9-]([a-z0-9.-]{0,62}[a-z0-9-])?$")]
    private static partial Regex NameRule();

    /// <summary>子網域：1–63 個小寫英文字母、數字、減號，頭尾不是減號</summary>
    [GeneratedRegex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$")]
    private static partial Regex SubRule();

    #endregion

    #region 模型

    /// <summary>下拉選單要列的</summary>
    public class Options
    {
        /// <summary>使用人的選項：每一個辦好的人員，value 是他的 AD，label 是姓名，hint 是公司信箱</summary>
        public List<Option> people { get; set; } = [];

        /// <summary>網域的選項：Cloudflare 上的網域；還沒連接是空的</summary>
        public List<Option> zones { get; set; } = [];
    }

    /// <summary>下拉選單的一個選項</summary>
    public class Option
    {
        /// <summary>送出的值</summary>
        public string value { get; set; } = string.Empty;

        /// <summary>顯示的字</summary>
        public string label { get; set; } = string.Empty;

        /// <summary>後面的小字</summary>
        public string hint { get; set; } = string.Empty;
    }

    /// <summary>儲存要的</summary>
    public class SaveInput : IPressed
    {
        /// <summary>哪一頁的代號</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>要寫的每一筆</summary>
        public List<Entry> rows { get; set; } = [];

        string IPressed.Page => "Index";

        IEnumerable<string> IPressed.Keys => rows.Select(one => new[] { "edit", "add" }[Convert.ToInt32(one.id.ToString() is "" or "0")]);
    }

    /// <summary>畫面送來的一筆：編號是 0 的是新增；沒送上來的欄位維持原值</summary>
    public class Entry
    {
        /// <summary>那一筆的編號；新增是 0</summary>
        public JsonElement id { get; set; }

        /// <summary>信箱名稱：@ 前面那一段（新增時才填）</summary>
        [StringLength(64)]
        public string? local_part { get; set; }

        /// <summary>子網域：網域前面那一段（新增時才填）</summary>
        [StringLength(63)]
        public string? sub { get; set; }

        /// <summary>網域：Cloudflare 上的一個網域（新增時才填）</summary>
        [StringLength(189)]
        public string? zone { get; set; }

        /// <summary>使用人：人員的 AD</summary>
        [StringLength(40)]
        public string? employee_no { get; set; }

        /// <summary>用途</summary>
        [StringLength(100)]
        public string? note { get; set; }
    }

    /// <summary>儲存時的一筆：現在的樣子和存好之後的樣子</summary>
    private sealed class Draft
    {
        /// <summary>是不是新增</summary>
        public bool fresh { get; set; }

        /// <summary>現在的樣子；新增的、已經不存在的是空的</summary>
        public vw_mailbox? held { get; set; }

        /// <summary>信箱名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>子網域</summary>
        public string sub { get; set; } = string.Empty;

        /// <summary>網域</summary>
        public string zone { get; set; } = string.Empty;

        /// <summary>這個信箱</summary>
        public string email { get; set; } = string.Empty;

        /// <summary>使用人：人員的 AD</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>用途</summary>
        public string note { get; set; } = string.Empty;
    }

    #endregion
}

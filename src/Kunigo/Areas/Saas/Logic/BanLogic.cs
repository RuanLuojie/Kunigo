using System.ComponentModel.DataAnnotations;
using System.Globalization;
using System.Net;
using System.Text.RegularExpressions;
using Models.Event;
using Models.Person;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Block;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>黑名單：還擋著的每一筆，手動新增、改到期時間、解除</summary>
/// <remarks>這一頁照公版：查一頁、儲存、解除和復原、紀錄。偵測規則擋的由資料庫寫進同一張名單；站台每個請求、登入照名單擋，Cloudflare 由 Kunigo.EdgeJob 同步。</remarks>
public partial class BanLogic(BanStore store, OrgStore org, GrantStore grants, ChangeStore changes, AuditStore audit)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "block";

    /// <summary>台北時間：到期時間照它填、照它顯示</summary>
    private static readonly TimeZoneInfo Taipei = TimeZoneInfo.FindSystemTimeZoneById("Asia/Taipei");

    /// <summary>國家的兩碼代號（ISO 3166-1）</summary>
    private static readonly HashSet<string> Countries =
        [.. CultureInfo.GetCultures(CultureTypes.SpecificCultures).Select(one => new RegionInfo(one.Name).TwoLetterISORegionName).Where(one => one.Length == 2 && one.All(char.IsAsciiLetterUpper))];

    /// <summary>每一個種類：名稱、值的格式對不對、格式不對時寫的例子</summary>
    private static readonly Dictionary<string, Kind> Kinds = new()
    {
        ["ip"] = new Kind { name = "IP", like = "203.0.113.7", fits = value => IPAddress.TryParse(value, out var ip) && ip.ToString() == value },
        ["network"] = new Kind { name = "網段", like = "203.0.113.0/24", fits = value => IPNetwork.TryParse(value, out _) },
        ["country"] = new Kind { name = "國家", like = "US", fits = Countries.Contains },
        ["user_agent"] = new Kind { name = "瀏覽器識別字", like = "sqlmap/1.8", fits = value => value.Length <= 500 },
        ["path"] = new Kind { name = "路徑", like = "/xmlrpc.php", fits = value => PathRule().IsMatch(value) },
        ["account"] = new Kind { name = "帳號", like = "99050101", fits = value => AccountRule().IsMatch(value) },
        ["target"] = new Kind { name = "信箱", like = "name@example.com", fits = value => MailRule().IsMatch(value) },
        ["email_domain"] = new Kind { name = "信箱網域", like = "example.com", fits = value => MailRule().IsMatch("a@" + value) },
    };

    #region 黑名單

    /// <summary>查一頁資料：還擋著的，照查詢區填的條件、表頭點的排序，只拿畫面上那一頁；沒指定排序時快到期的在上面，一直擋的在最後</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_block_list> List(PageData.Find find)
    {
        // 條件：還擋著的，加上查詢區填的
        var found = store.QueryBlockItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_block_list.state), "blocked"), .. PageData.Terms(find)],
            sort = find.sort ?? nameof(vw_block_list.expires_at),
            desc = find.sort != null && find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new PageData.Sheet<vw_block_list> { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>查紀錄：黑名單的紀錄，新的在上面，只拿一頁</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet Log(PageData.LogFind find) =>
        PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, find)));

    /// <summary>儲存：新增一筆、改一筆的到期時間，或一次改很多筆；有任何一筆寫不成就全部不寫，回原因</summary>
    /// <param name="input">要寫的每一筆（編號是 0 的是新增；改的只收到期時間）</param>
    /// <param name="visit">這次請求送來的每一項：新增的會不會擋到自己照它比</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="accountId">誰做的：帳號編號</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Save(SaveInput input, AuditLogic.Visit visit, string actorNo, int accountId, CancellationToken cancellationToken)
    {
        // 自己的信箱；站台自己的網址
        var now = DateTime.UtcNow;
        var mail = string.Concat(Person(actorNo)?.email).ToLowerInvariant();
        var pages = grants.QueryGrantList(accountId).Select(row => "/" + row.url).Append(visit.path).ToHashSet(StringComparer.OrdinalIgnoreCase);

        // 每一筆：現在的樣子（新增的是同一個種類、同一個值以前擋過的那一列）、存好之後的樣子
        var drafts = input.rows.Select(row =>
        {
            var fresh = row.id == 0;
            var type = string.Concat(row.type);
            var value = Tidy(type, string.Concat(row.value).Trim());
            var held = fresh
                ? store.QueryBlockItems(new PageQuery.Search { terms = [Is(nameof(vw_block_list.type), type), Is(nameof(vw_block_list.value), value)], take = 1 }).rows.FirstOrDefault()
                : store.QueryBlockItem(row.id);
            var kind = Kinds.GetValueOrDefault(type);
            var fits = fresh && value != "" && kind?.fits(value) == true;
            var due = row.expires_wall ?? (fresh ? "" : string.Concat(held?.expires_wall));
            var read = DateTime.TryParseExact(due, "yyyy-MM-ddTHH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out var wall);

            return new Draft
            {
                fresh = fresh,
                held = held,
                kind = kind,
                type = fresh ? type : string.Concat(held?.type),
                value = fresh ? value : string.Concat(held?.value),
                fits = fits,
                person = fits && type == "account" ? Person(value) : null,
                // 自己的帳號、信箱、信箱網域、站台自己的網址，或這次請求送來的那一項
                mine = fits && (BlockLogic.Blocked([new vw_block { type = type, value = value }], [], visit).Count > 0 || type switch
                {
                    "account" => value == actorNo,
                    "target" => value == mail,
                    "email_domain" => mail.EndsWith("@" + value, StringComparison.Ordinal),
                    "path" => pages.Contains(value),
                    _ => false,
                }),
                // 沒有改的到期時間照原本的，不取到分
                expires = !fresh && due == held?.expires_wall ? held.expires_at : read ? TimeZoneInfo.ConvertTimeToUtc(wall, Taipei) : null,
                unread = due != "" && !read,
            };
        }).ToList();

        // 寫不成的原因
        var reasons = drafts.SelectMany(one => new[]
        {
            (when: !one.fresh && one.held?.state != "blocked", text: "這一筆已經到期或解除，重新整理後再看"),
            (when: one.fresh && one.kind == null, text: "要選種類"),
            (when: one.fresh && one.kind != null && !one.fits, text: $"{one.kind?.name}的格式不對，例：{one.kind?.like}"),
            (when: one.fits && one.type == "account" && one.person == null, text: $"沒有編號是 {one.value} 的人員"),
            (when: one.fits && one.held?.state == "blocked", text: $"{one.value} 已經在黑名單上"),
            (when: one.mine, text: "這一筆會擋到你自己"),
            (when: one.unread || one.expires <= now, text: "到期時間要比現在晚"),
        }).Where(one => one.when).Select(one => one.text).Distinct().ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫：新增的從現在開始擋；改的只換到期時間；到期時間跟原本一樣的不寫
        var touched = drafts.Where(one => one.fresh || one.expires != one.held!.expires_at).ToList();
        var rows = touched.Select(one => new block_list
        {
            id = one.held?.id ?? 0,
            type = one.type,
            value = one.value,
            reason = one.fresh ? "手動" : one.held!.reason!,
            rule_id = one.fresh ? null : one.held!.rule_id,
            blocked_by = one.fresh ? actorNo : one.held!.blocked_by,
            expires_at = one.expires,
            blocked_at = one.fresh ? now : one.held!.blocked_at.GetValueOrDefault(),
        }).ToList();
        store.InsertBlockListList(rows);

        // 每一筆記一筆紀錄：新增，或到期時間從什麼改成什麼
        await audit.InsertEventLogListAsync([.. touched.Zip(rows, (one, row) => PageData.ChangeRow(PageKey, actorNo, row.id.ToString(), one.name, one.fresh ? "create" : "update",
            one.fresh ? [] : [new PageData.Change { name = "到期時間", from = string.Concat(one.held!.expires_text), to = Shown(one.expires) }]))], cancellationToken);

        return PageData.Answer.Success("已儲存", rows.Select(row => row.id).Concat(drafts.Select(one => one.held?.id ?? 0)).First().ToString(), drafts[0].name);
    }

    /// <summary>對一筆做一件事：解除（不再擋，10 秒內可以復原）、復原（照原本的到期時間繼續擋）</summary>
    /// <param name="input">哪一筆、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(PageData.ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 現在的那一筆
        var row = store.QueryBlockItem(int.TryParse(input.id, out var id) ? id : 0);

        // 做不成的原因
        var reasons = new[]
        {
            (when: input.action is not ("lift" or "restore"), text: "沒有這個動作"),
            (when: input.action == "lift" && row?.state != "blocked", text: "這一筆已經到期或解除，重新整理後再看"),
            (when: input.action == "restore" && row?.can_restore != true, text: "超過 10 秒，無法復原；要擋就重新新增"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 解除：記下解除的時刻；復原：把那個時刻拿掉
        store.InsertBlockListList([new block_list
        {
            id = row!.id.GetValueOrDefault(),
            type = row.type!,
            value = row.value!,
            reason = row.reason!,
            rule_id = row.rule_id,
            blocked_by = row.blocked_by,
            expires_at = row.expires_at,
            lifted_at = input.action == "lift" ? DateTime.UtcNow : null,
            blocked_at = row.blocked_at.GetValueOrDefault(),
        }]);

        // 記一筆紀錄
        var name = string.Concat(row.value_text);
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, id.ToString(), name, input.action, [])], cancellationToken);

        return PageData.Answer.Success(new Dictionary<string, string> { ["lift"] = "已解除 ", ["restore"] = "已復原 " }[input.action] + name, id.ToString(), name);
    }

    #endregion

    #region 機械動作

    /// <summary>一位人員：AD 指到的那一位；沒有是空的</summary>
    /// <param name="employeeNo">人員的 AD</param>
    private vw_principal? Person(string employeeNo) =>
        org.QueryPrincipalItems(new OrgStore.Search
        {
            terms = [new OrgStore.Term { field = nameof(vw_principal.type), value = "user" }, new OrgStore.Term { field = nameof(vw_principal.employee_no), value = employeeNo }, new OrgStore.Term { field = nameof(vw_principal.state), how = "not", value = "deleted" }],
            take = 1,
        }).rows.FirstOrDefault();

    /// <summary>到期時間在畫面上的字：台北時間；空的是「一直擋」</summary>
    /// <param name="at">到期時間</param>
    private static string Shown(DateTime? at) =>
        at is { } due ? TimeZoneInfo.ConvertTimeFromUtc(due, Taipei).ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture) : "一直擋";

    /// <summary>值寫成名單上的樣子：國家大寫；信箱、信箱網域小寫；位址寫成標準的寫法；網段寫成它的第一個位址（例：10.9.3.4/16 是 10.9.0.0/16）</summary>
    /// <param name="type">種類</param>
    /// <param name="value">畫面填的值</param>
    private static string Tidy(string type, string value) => type switch
    {
        "country" => value.ToUpperInvariant(),
        "target" => value.ToLowerInvariant(),
        "email_domain" => value.ToLowerInvariant().TrimStart('@'),
        "ip" => value.Contains(':') && IPAddress.TryParse(value, out var ip) ? ip.ToString() : value,
        "network" => First(value),
        _ => value,
    };

    /// <summary>網段寫成它的第一個位址加長度；看不懂的原樣</summary>
    /// <param name="value">畫面填的網段</param>
    private static string First(string value)
    {
        var parts = value.Split('/');
        var bits = parts.Length == 2 && int.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out var size) ? size : int.MaxValue;
        var bytes = IPAddress.TryParse(parts[0], out var ip) ? ip.GetAddressBytes() : [];

        return bits > bytes.Length * 8 || bytes.Length == 0
            ? value
            : $"{new IPAddress([.. bytes.Select((one, index) => (byte)(one & (0xFF << (8 - Math.Clamp(bits - index * 8, 0, 8)))))])}/{bits}";
    }

    /// <summary>一個「一樣」的條件</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">比什麼</param>
    private static PageQuery.Term Is(string field, string value) =>
        new() { field = field, how = "is", value = value };

    /// <summary>路徑：/ 開頭，沒有空白、? 和 #</summary>
    [GeneratedRegex(@"^/[^\s?#]*$")]
    private static partial Regex PathRule();

    /// <summary>帳號：八位數字</summary>
    [GeneratedRegex("^[0-9]{8}$")]
    private static partial Regex AccountRule();

    /// <summary>信箱</summary>
    [GeneratedRegex(@"^[^\s@]+@([a-z0-9-]+\.)+[a-z]{2,}$")]
    private static partial Regex MailRule();

    #endregion

    #region 模型

    /// <summary>儲存要的</summary>
    public class SaveInput : IPressed
    {
        /// <summary>哪一頁的代號</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>要寫的每一筆</summary>
        public List<Entry> rows { get; set; } = [];

        string IPressed.Page => "Index";

        IEnumerable<string> IPressed.Keys => rows.Select(one => new[] { "edit", "add" }[Convert.ToInt32(one.id == 0)]);
    }

    /// <summary>畫面送來的一筆：編號是 0 的是新增；改的只收到期時間</summary>
    public class Entry
    {
        /// <summary>那一筆的編號；新增是 0</summary>
        public int id { get; set; }

        /// <summary>種類（新增時才填）</summary>
        [StringLength(40)]
        public string? type { get; set; }

        /// <summary>值（新增時才填）</summary>
        [StringLength(600)]
        public string? value { get; set; }

        /// <summary>到期時間，台北時間（2026-12-16T14:30）；空字串是一直擋，沒送是維持原本的</summary>
        [StringLength(16)]
        public string? expires_wall { get; set; }
    }

    /// <summary>一個種類</summary>
    private sealed class Kind
    {
        /// <summary>畫面上的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>格式不對時寫的例子</summary>
        public string like { get; set; } = string.Empty;

        /// <summary>值的格式對不對</summary>
        public Func<string, bool> fits { get; set; } = _ => false;
    }

    /// <summary>儲存時的一筆：現在的樣子和存好之後的樣子</summary>
    private sealed class Draft
    {
        /// <summary>是不是新增</summary>
        public bool fresh { get; set; }

        /// <summary>現在的樣子；新增的是同一個值以前擋過的那一列，沒有是空的</summary>
        public vw_block_list? held { get; set; }

        /// <summary>[新增] 選的種類；沒選是空的</summary>
        public Kind? kind { get; set; }

        /// <summary>種類</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>值</summary>
        public string value { get; set; } = string.Empty;

        /// <summary>[新增] 值的格式對</summary>
        public bool fits { get; set; }

        /// <summary>[新增] 帳號指到的人；沒有是空的</summary>
        public vw_principal? person { get; set; }

        /// <summary>[新增] 會擋到自己</summary>
        public bool mine { get; set; }

        /// <summary>到期時間；空的是一直擋</summary>
        public DateTime? expires { get; set; }

        /// <summary>到期時間看不懂</summary>
        public bool unread { get; set; }

        /// <summary>畫面上的名稱：值，帳號後面加姓名</summary>
        public string name => fresh ? $"{value} {person?.name}".Trim() : string.Concat(held?.value_text);
    }

    #endregion
}

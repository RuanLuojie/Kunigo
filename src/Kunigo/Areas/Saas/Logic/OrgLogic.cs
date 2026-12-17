using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using Models.Person;
using Npgsql;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>組織與人員：人員、角色、部門三頁的查、存、辦好、發加入碼、更換密碼、停用、刪除、復原</summary>
/// <remarks>三頁讀同一支 vw_principal，只差 type（kind：people 是 user、roles 是 role、depts 是 organization）。
/// 狀態、名稱、筆數都是資料庫算好的；紀錄由資料庫在寫入時自己記。</remarks>
public partial class OrgLogic(OrgStore store, GrantStore grants, MailStore letters)
{
    /// <summary>每一頁讀的是哪一種主體</summary>
    private static readonly Dictionary<string, string> Types = new() { ["people"] = "user", ["roles"] = "role", ["depts"] = "organization" };

    /// <summary>下拉選單一次最多列幾項</summary>
    private const int Most = 1000;

    /// <summary>復原的期限：畫面上寫 10 秒，多留 5 秒給網路</summary>
    private static readonly TimeSpan Grace = TimeSpan.FromSeconds(15);

    /// <summary>英文全名：英文字母，用一個點分成名和姓</summary>
    [GeneratedRegex(@"^[A-Za-z]+\.[A-Za-z]+$")]
    private static partial Regex EnglishName();

    /// <summary>信箱：@ 前後都有字，後面有點</summary>
    [GeneratedRegex(@"^[^@\s]+@[^@\s]+\.[^@\s]+$")]
    private static partial Regex Mailbox();

    /// <summary>打開一頁：表單、查詢區的下拉選單要列的部門、角色、人員、功能</summary>
    /// <param name="accountId">登入的人的編號</param>
    public Options Open(int accountId)
    {
        // 查：沒刪除的部門（照上下層排）、角色、人員，登入的人功能選單上的每一項，和每個畫面的按鈕
        var orgs = store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("type", "organization"), Not("state", "deleted")], sort = "path", take = Most }).rows;
        var roles = store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("type", "role"), Not("state", "deleted")], sort = "employee_no", take = Most }).rows;
        var people = store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("type", "user"), Not("state", "deleted")], sort = "employee_no", take = Most }).rows;
        var granted = grants.QueryGrantList(accountId);
        var menu = GrantLogic.Navigation(granted);

        // 攤成下拉選單要的樣子
        return new Options
        {
            orgs = [.. orgs.Select(one => new Option { value = one.employee_no ?? "", label = one.name ?? "", hint = one.org_name ?? "", path = one.path ?? "", level = one.level ?? 0 })],
            roles = [.. roles.Select(one => new Option { value = one.employee_no ?? "", label = one.name ?? "", hint = one.org_name ?? "", org = one.org_no ?? "" })],
            people = [.. people.Select(one => new Option { value = one.employee_no ?? "", label = one.name ?? "", hint = one.org_name ?? "" })],
            assets = [.. menu.Select(one => new Option
            {
                value = one.code ?? "",
                label = one.title ?? "",
                level = new[] { one.parent_code == null, one.parent_code == one.module_code }.TakeWhile(top => !top).Count(),
                page = one.asset_type == "page",
                parts = [.. granted.Where(part => part.type == "asset" && part.asset_type == "component" && part.parent_code == one.code).OrderBy(part => part.seat).Select(part => new Option { value = part.code ?? "", label = part.title ?? "" })],
            })],
        };
    }

    /// <summary>查一頁資料：照查詢區填的條件、表頭點的排序，只拿畫面上那一頁</summary>
    /// <param name="find">哪一頁、條件、排序、從第幾筆拿幾筆</param>
    public Sheet List(Find find)
    {
        // 條件：這一頁的那一種、沒刪除的；輸入框是包含打的字，下拉選單是一樣
        var terms = new[] { Is("type", Types.GetValueOrDefault(find.kind, "")), Not("state", "deleted") }
            .Concat(find.has.Where(one => one.Value.Trim() != "").Select(one => new OrgStore.Term { field = one.Key, how = "has", value = one.Value.Trim() }))
            .Concat(find.@is.Where(one => one.Value != "").Select(one => Is(one.Key, one.Value)));

        // 查：沒指定排序時，部門照上下層、其他照編號
        var found = store.QueryPrincipalItems(new OrgStore.Search
        {
            terms = [.. terms],
            sort = find.sort ?? new Dictionary<string, string> { ["depts"] = "path" }.GetValueOrDefault(find.kind, "employee_no"),
            desc = find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new Sheet { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>查紀錄：這一頁那一種資料的紀錄，新的在上面，只拿一頁；可以只看某一筆的、照操作的人、照哪一筆查</summary>
    /// <param name="find">哪一頁、哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public LogSheet Log(LogFind find)
    {
        // 條件：紀錄列、改的是這一頁的那一種
        var terms = new[] { Is("type", "change"), Is("target_type", Types.GetValueOrDefault(find.kind, "")) }
            .Concat(new[] { Is("target_no", find.no ?? "") }.Where(one => one.value != ""))
            .Concat(new[] { ("actor_name", find.who), ("target_name", find.name) }.Where(one => !string.IsNullOrWhiteSpace(one.Item2))
                .Select(one => new OrgStore.Term { field = one.Item1, how = "has", value = one.Item2!.Trim() }));

        // 查：新的在上面
        var found = store.QueryPrincipalItems(new OrgStore.Search { terms = [.. terms], sort = "id", desc = true, skip = find.skip, take = Math.Clamp(find.take, 1, 100) });

        // 攤成一行一行：時間、誰、做了什麼、哪一筆、改了哪些欄位
        return new LogSheet
        {
            total = found.total,
            rows = [.. found.rows.Select(one => new LogLine
            {
                at = one.created_text ?? "",
                who = one.actor_name ?? "—",
                act = one.action_name ?? "",
                name = one.target_name ?? "",
                notes = [.. JsonSerializer.Deserialize<List<Change>>(one.changes ?? "[]")!.Select(change => $"{change.name}：{change.from} → {change.to}")],
            })],
        };
    }

    /// <summary>儲存：新增一筆、修改一筆，或一次改很多筆；有任何一筆寫不成就全部不寫，回原因</summary>
    /// <param name="input">哪一頁、要寫的每一筆（編號是 0 的是新增；沒送上來的欄位維持原值）</param>
    public Answer Save(SaveInput input)
    {
        var type = Types.GetValueOrDefault(input.kind, "");

        // 查：每一筆現在的樣子（新增的沒有）
        var held = input.rows.Where(row => row.id != 0).Select(row => store.QueryPrincipalItem(row.id)).OfType<vw_principal>()
            .Where(one => one.type == type && one.state != "deleted").ToDictionary(one => one.id ?? 0);

        // 攤成要寫的樣子：送上來的蓋過現在的，沒送的維持原值；人員屬於誰是主要角色加兼任的角色，角色、部門是所屬的那一個
        // 要檢查的欄位（sent）：新增的每一欄都檢查；修改的只檢查這次送上來的，沒送的維持原值、不檢查
        var drafts = input.rows.Select(row =>
        {
            var now = held.GetValueOrDefault(row.id);
            var main = (row.role_no ?? now?.role_no ?? "").Trim();
            var others = (row.other_role_nos ?? now?.other_role_nos ?? []).Where(no => no != main).Distinct().ToList();
            var org = (row.org_no ?? now?.org_no ?? "").Trim();
            return new Draft
            {
                id = row.id,
                missing = row.id != 0 && now == null,
                no = now?.employee_no ?? "",
                name = (row.name ?? now?.name ?? "").Trim(),
                english_name = (row.english_name ?? now?.english_name ?? "").Trim(),
                forward_to = (row.forward_to ?? now?.forward_to ?? "").Trim(),
                description = (row.description ?? now?.description ?? "").Trim(),
                parents = type == "user" ? [.. new[] { main }.Where(no => no != "").Concat(others)] : [.. new[] { org }.Where(no => no != "")],
                managers = row.manager_nos ?? now?.manager_nos ?? [],
                assets = row.asset_codes ?? now?.asset_codes ?? [],
                domain = now?.domain,
                sent = [.. new (string Name, bool Given)[]
                {
                    ("name", row.name != null), ("english_name", row.english_name != null), ("forward_to", row.forward_to != null),
                    ("description", row.description != null), ("parents", row.role_no != null || row.other_role_nos != null || row.org_no != null),
                    ("managers", row.manager_nos != null),
                }.Where(each => row.id == 0 || each.Given).Select(each => each.Name)],
            };
        }).ToList();

        // 查：填的角色、部門、負責人是不是真的有（沒刪除的）；部門多查它的上下層，上層不能是自己或自己底下的
        var asked = drafts.SelectMany(one => one.parents.Concat(one.managers)).Distinct().ToList();
        var known = asked.SelectMany(no => store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("employee_no", no), Not("state", "deleted")], take = 1 }).rows)
            .ToDictionary(one => one.employee_no ?? "");
        var wanted = new Dictionary<string, string> { ["user"] = "role", ["role"] = "organization", ["organization"] = "organization" }.GetValueOrDefault(type, "");

        // 收齊寫不成的原因
        var reasons = drafts.SelectMany(one => new (bool When, string Text)[]
        {
            (type == "", "沒有這一頁"),
            (one.missing, "找不到這一筆，可能已經被刪除"),
            (type == "user" && one.sent.Contains("name") && one.name.Length is < 1 or > 100, "姓名要 1–100 個字"),
            (type != "user" && one.sent.Contains("name") && one.name.Length is < 1 or > 100, "名稱要 1–100 個字"),
            (type == "user" && one.sent.Contains("english_name") && (one.english_name.Length > 100 || !EnglishName().IsMatch(one.english_name)), "英文全名要用一個點分成名和姓，只用英文字母（例：Xiaoming.Wang）"),
            (type == "user" && one.sent.Contains("forward_to") && (one.forward_to.Length > 255 || !Mailbox().IsMatch(one.forward_to)), "本人信箱的格式不對"),
            (type == "user" && one.sent.Contains("parents") && (one.parents.Count == 0 || one.parents.Any(no => known.GetValueOrDefault(no)?.type != wanted)), "至少要有一個角色"),
            (type == "role" && one.sent.Contains("parents") && (one.parents.Count == 0 || one.parents.Any(no => known.GetValueOrDefault(no)?.type != wanted)), "要選所屬部門"),
            (type == "organization" && one.sent.Contains("parents") && one.parents.Any(no => known.GetValueOrDefault(no)?.type != wanted), "找不到上層部門"),
            (type == "organization" && one.sent.Contains("parents") && one.no != "" && one.parents.Any(no => (known.GetValueOrDefault(no)?.path ?? "").Split('/').Contains(one.no)), $"「{one.name}」不能放在自己或自己底下的部門"),
            (type == "organization" && one.sent.Contains("managers") && one.managers.Any(no => known.GetValueOrDefault(no)?.type != "user"), "找不到負責人"),
            (type != "user" && one.sent.Contains("description") && one.description.Length > 500, "說明最多 500 個字"),
        }).Where(one => one.When).Select(one => one.Text).Distinct().ToList();

        // 有原因就不寫，只回原因
        var blocked = reasons.Count > 0;
        var answers = new Dictionary<bool, Func<Answer>>
        {
            [true] = () => Answer.Error(string.Join("；", reasons)),
            [false] = () =>
            {
                // 寫：人員才有英文全名、本人信箱；角色、部門才有說明；公司信箱重複由資料庫擋
                var rows = drafts.Select(one => new principal
                {
                    id = one.id,
                    type = type,
                    name = one.name,
                    english_name = type == "user" && one.english_name != "" ? one.english_name : null,
                    forward_to = type == "user" && one.forward_to != "" ? one.forward_to : null,
                    description = type == "user" || one.description == "" ? null : one.description,
                    parent_nos = one.parents,
                    manager_nos = one.managers,
                    asset_codes = one.assets,
                    domain = one.domain,
                }).ToList();

                try
                {
                    store.InsertPrincipalList(rows);
                }
                catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation, ConstraintName: "principal_email" })
                {
                    return Answer.Error("這個公司信箱已經有人用了");
                }

                // 回：寫好的第一筆是哪一筆，畫面要停在它上面
                var done = Answer.Success(rows.Count == 1 ? $"已儲存 {rows[0].name}" : $"已修改 {rows.Count} 筆");
                done.id = rows[0].id;
                return done;
            },
        };

        return answers[blocked]();
    }

    /// <summary>對一筆做一件事：辦好（ready）、發加入碼（join）、更換密碼（password）、停用（suspend）、刪除（delete）、復原剛才的刪除（restore）</summary>
    /// <param name="input">哪一頁、哪一筆、做什麼；停用和刪除人員要帶打出來的名稱，發加入碼可以帶到期時間</param>
    public Answer Act(ActInput input)
    {
        var type = Types.GetValueOrDefault(input.kind, "");

        // 查：那一筆現在的樣子；刪除部門要多知道底下還有幾個沒刪除的子部門，復原要找出剛才刪除的那一列
        var held = new[] { store.QueryPrincipalItem(input.id) }.OfType<vw_principal>().Where(one => one.type == type).ToList();
        var one = held.FirstOrDefault() ?? new vw_principal();
        var no = one.employee_no ?? "";
        var children = input.action == "delete" && type == "organization"
            ? store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("type", "organization"), Is("org_no", no), Not("state", "deleted")], take = 1 }).total
            : 0;
        var removed = input.action == "restore"
            ? store.QueryPrincipalItems(new OrgStore.Search { terms = [Is("type", "delete"), Is("target_no", no)], sort = "id", desc = true, take = 1 }).rows
            : [];
        var typed = (input.name ?? "").Trim() == (one.name ?? "");
        var below = (one.role_count ?? 0) + children;

        // 收齊做不成的原因
        var reasons = new (bool When, string Text)[]
        {
            (held.Count == 0, "找不到這一筆，可能已經被刪除"),
            (held.Count > 0 && input.action != "restore" && one.state == "deleted", "這一筆已經刪除了"),
            (held.Count > 0 && !new[] { "ready", "join", "password", "suspend", "delete", "restore" }.Contains(input.action), "沒有這個動作"),
            (input.action == "ready" && (type != "user" || one.state != "created"), "只有狀態是「建立」的人員可以辦好"),
            (input.action == "join" && (type != "user" || one.state != "ready"), "只有狀態是「辦好」的人員可以發加入碼"),
            (input.action == "join" && input.expires <= DateTimeOffset.UtcNow, "到期時間要比現在晚"),
            (input.action == "password" && (type != "user" || one.state != "ready"), "只有狀態是「辦好」的人員可以更換密碼"),
            (new[] { "ready", "password" }.Contains(input.action) && type == "user" && held.Count > 0 && string.IsNullOrWhiteSpace(one.forward_to ?? one.email), "這個人沒有本人信箱，密碼寄不到；先填本人信箱"),
            (input.action == "join" && type == "user" && held.Count > 0 && string.IsNullOrWhiteSpace(one.forward_to ?? one.email), "這個人沒有本人信箱，加入碼寄不到；先填本人信箱"),
            (input.action == "suspend" && one.state == "suspended", "這一筆已經停用了"),
            (input.action == "suspend" && held.Count > 0 && !typed, "名稱打得不一樣"),
            (input.action == "delete" && type == "user" && held.Count > 0 && !typed, "名稱打得不一樣"),
            (input.action == "delete" && type == "role" && (one.user_count ?? 0) > 0, $"還有 {one.user_count} 位人員是這個角色，先替他們換角色"),
            (input.action == "delete" && type == "organization" && below > 0, $"這個部門底下還有 {below} 個角色或子部門，先搬走或刪除"),
            (input.action == "restore" && (type == "user" || removed.Count == 0), "這一筆沒有被刪除"),
            (input.action == "restore" && removed.Any(row => row.created_at < DateTime.UtcNow - Grace), "超過 10 秒，不能復原了"),
        }.Where(each => each.When).Select(each => each.Text).ToList();

        // 做：辦好、更換密碼、停用、刪除各寫一列事件；復原是把刪除那一列拿掉；加入碼由資料庫發，發了排一封「加入碼已換新」寄到本人信箱（加入碼鎖在信裡）。
        // 密碼由資料庫在寫入時自己產生；信（歡迎信、登入密碼已換新、停用和刪除的通知）也由資料庫在寫入時自己排
        var acts = new Dictionary<string, Func<Answer>>
        {
            ["ready"] = () => { store.InsertPrincipalList([Event("ready", no)]); return Answer.Success($"已辦好 {one.name}"); },
            ["password"] = () => { store.InsertPrincipalList([Event("password", no, RenewedBy)]); return Answer.Success($"已更換 {one.name} 的密碼，新密碼寄到本人信箱"); },
            ["suspend"] = () => { store.InsertPrincipalList([Event("suspend", no)]); return Answer.Success($"已停用 {one.name}"); },
            ["delete"] = () => { store.InsertPrincipalList([Event("delete", no)]); return Answer.Success($"已刪除 {one.name}"); },
            ["restore"] = () => { store.DeletePrincipalList([.. removed.Select(row => row.id ?? 0)]); return Answer.Success($"已復原 {one.name}"); },
            ["join"] = () =>
            {
                var done = Answer.Success($"{one.name} 的加入碼");
                done.secret = store.InsertJoinCode(no, input.expires?.UtcDateTime);
                letters.InsertMailList([new Models.Mail.mail
                {
                    type = "mail",
                    recipients = [one.forward_to ?? one.email ?? ""],
                    template_id = "join_code_renewed",
                    template_variables = JsonSerializer.Serialize(new Dictionary<string, string>
                    {
                        ["name"] = one.name ?? "",
                        ["account"] = one.email ?? "",
                        ["sent_at"] = TimeZoneInfo.ConvertTime(DateTimeOffset.UtcNow, Taipei).ToString("yyyy-MM-dd HH:mm"),
                        ["expires"] = input.expires is { } until ? TimeZoneInfo.ConvertTime(until, Taipei).ToString("yyyy-MM-dd HH:mm") + "（台北時間）" : "不會過期",
                    }),
                    secret_plain = JsonSerializer.Serialize(new Dictionary<string, string> { ["join_code"] = done.secret }),
                }]);
                return done;
            },
        };

        var answer = reasons.Count > 0 ? Answer.Error(string.Join("；", reasons)) : acts[input.action]();
        answer.id = input.id;
        return answer;
    }

    /// <summary>哪一頁的代號換成那一頁的動作名字：people 是 People</summary>
    /// <param name="kind">people、roles、depts</param>
    private static string PageName(string kind) =>
        System.Globalization.CultureInfo.InvariantCulture.TextInfo.ToTitleCase(kind);

    /// <summary>一個「一樣」的條件</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">要一樣的值</param>
    private static OrgStore.Term Is(string field, string value) => new() { field = field, how = "is", value = value };

    /// <summary>一個「不一樣」的條件（沒有值也算不一樣）</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">不能是的值</param>
    private static OrgStore.Term Not(string field, string value) => new() { field = field, how = "not", value = value };

    /// <summary>信裡的時間用的時區</summary>
    private static readonly TimeZoneInfo Taipei = TimeZoneInfo.FindSystemTimeZoneById("Asia/Taipei");

    /// <summary>「登入密碼已換新」那封信裡寫的原因：系統管理員在人員面板按了「更換密碼」</summary>
    private const string RenewedBy = """{"reason":"系統管理員替您更換了登入密碼。","reason_short":"系統管理員更換"}""";

    /// <summary>一列事件：對哪一筆做了什麼</summary>
    /// <param name="type">ready、password、suspend、delete</param>
    /// <param name="no">那一筆的 AD</param>
    /// <param name="description">更換密碼時，信裡要多帶的變數（JSON）；其他的不用</param>
    private static principal Event(string type, string no, string? description = null) =>
        new() { type = type, parent_nos = [no], manager_nos = [], asset_codes = [], description = description };

    #region 模型

    /// <summary>下拉選單要列的</summary>
    public class Options
    {
        /// <summary>部門，照上下層排</summary>
        public List<Option> orgs { get; set; } = [];

        /// <summary>角色</summary>
        public List<Option> roles { get; set; } = [];

        /// <summary>人員</summary>
        public List<Option> people { get; set; } = [];

        /// <summary>功能，照功能選單的順序</summary>
        public List<Option> assets { get; set; } = [];
    }

    /// <summary>下拉選單的一項</summary>
    public class Option
    {
        /// <summary>值：AD，或功能的代碼</summary>
        public string value { get; set; } = string.Empty;

        /// <summary>顯示的字</summary>
        public string label { get; set; } = string.Empty;

        /// <summary>後面的小字：所屬的部門</summary>
        public string hint { get; set; } = string.Empty;

        /// <summary>[角色] 所屬部門的 AD</summary>
        public string org { get; set; } = string.Empty;

        /// <summary>[部門] 從最上層一路到它的 AD</summary>
        public string path { get; set; } = string.Empty;

        /// <summary>[部門][功能] 在第幾層，最上層是 0</summary>
        public int level { get; set; }

        /// <summary>[功能] 是不是一個畫面</summary>
        public bool page { get; set; }

        /// <summary>[功能] 那個畫面的每一顆按鈕</summary>
        public List<Option> parts { get; set; } = [];
    }

    /// <summary>查一頁資料要的</summary>
    public class Find
    {
        /// <summary>哪一頁：people、roles、depts</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>從第幾筆開始（第一筆是 0）</summary>
        public int start { get; set; }

        /// <summary>拿幾筆</summary>
        public int length { get; set; } = 10;

        /// <summary>照哪一欄排（vw_principal 的欄名）；空的照這一頁原本的順序</summary>
        [StringLength(40)]
        public string? sort { get; set; }

        /// <summary>是不是由大到小</summary>
        public bool desc { get; set; }

        /// <summary>輸入框的條件：欄名和打的字（包含）</summary>
        public Dictionary<string, string> has { get; set; } = [];

        /// <summary>下拉選單的條件：欄名和選的值（一樣）</summary>
        public Dictionary<string, string> @is { get; set; } = [];

        /// <summary>剛存好的那一筆的編號：有值時回它所在的那一頁</summary>
        public int? seek { get; set; }
    }

    /// <summary>一頁資料</summary>
    public class Sheet
    {
        /// <summary>這一頁的每一筆</summary>
        public List<vw_principal> rows { get; set; } = [];

        /// <summary>對得上條件的一共幾筆</summary>
        public int total { get; set; }

        /// <summary>這一頁從第幾筆開始</summary>
        public int start { get; set; }

        /// <summary>要找的那一筆對不對得上現在的條件</summary>
        public bool seen { get; set; } = true;
    }

    /// <summary>查紀錄要的</summary>
    public class LogFind
    {
        /// <summary>哪一頁：people、roles、depts</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>只看這一筆的：它的 AD；空的是這一頁的每一筆</summary>
        [StringLength(40)]
        public string? no { get; set; }

        /// <summary>操作的人（包含打的字）</summary>
        [StringLength(100)]
        public string? who { get; set; }

        /// <summary>哪一筆（名稱包含打的字）</summary>
        [StringLength(100)]
        public string? name { get; set; }

        /// <summary>從第幾筆開始</summary>
        public int skip { get; set; }

        /// <summary>拿幾筆</summary>
        public int take { get; set; } = 20;
    }

    /// <summary>一頁紀錄</summary>
    public class LogSheet
    {
        /// <summary>這一頁的每一行，新的在上面</summary>
        public List<LogLine> rows { get; set; } = [];

        /// <summary>對得上條件的一共幾筆</summary>
        public int total { get; set; }
    }

    /// <summary>紀錄的一行</summary>
    public class LogLine
    {
        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>誰做的</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>做了什麼</summary>
        public string act { get; set; } = string.Empty;

        /// <summary>哪一筆</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>改了哪些欄位：「名稱：舊值 → 新值」</summary>
        public List<string> notes { get; set; } = [];
    }

    /// <summary>紀錄裡改的一個欄位（vw_principal 的 changes 裡的一項）</summary>
    public class Change
    {
        /// <summary>欄位的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>舊值</summary>
        public string from { get; set; } = string.Empty;

        /// <summary>新值</summary>
        public string to { get; set; } = string.Empty;
    }

    /// <summary>儲存時畫面送上來的</summary>
    public class SaveInput : IPressed
    {
        /// <summary>哪一頁：people、roles、depts</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>要寫的每一筆</summary>
        public List<Entry> rows { get; set; } = [];

        string IPressed.Page => PageName(kind);

        IEnumerable<string> IPressed.Keys => rows.Select(one => new[] { "edit", "add" }[Convert.ToInt32(one.id == 0)]);
    }

    /// <summary>要寫的一筆：沒送上來（空）的欄位維持原值</summary>
    public class Entry
    {
        /// <summary>編號；0 是新增</summary>
        public int id { get; set; }

        /// <summary>姓名，或角色、部門的名稱</summary>
        [StringLength(100)]
        public string? name { get; set; }

        /// <summary>[人員] 英文全名</summary>
        [StringLength(100)]
        public string? english_name { get; set; }

        /// <summary>[人員] 本人信箱</summary>
        [StringLength(255)]
        public string? forward_to { get; set; }

        /// <summary>[角色] 說明</summary>
        [StringLength(500)]
        public string? description { get; set; }

        /// <summary>[人員] 主要角色的 AD</summary>
        [StringLength(40)]
        public string? role_no { get; set; }

        /// <summary>[人員] 兼任的角色的 AD</summary>
        public List<string>? other_role_nos { get; set; }

        /// <summary>[角色] 所屬部門、[部門] 上層部門的 AD；空字串是沒有上層</summary>
        [StringLength(40)]
        public string? org_no { get; set; }

        /// <summary>[部門] 負責人的 AD</summary>
        public List<string>? manager_nos { get; set; }

        /// <summary>[角色] 能用的功能的代碼；不能按的按鈕是「-」加按鈕的代碼</summary>
        public List<string>? asset_codes { get; set; }
    }

    /// <summary>一筆要寫的樣子（送上來的蓋過現在的之後）</summary>
    private sealed class Draft
    {
        /// <summary>編號；0 是新增</summary>
        public int id { get; set; }

        /// <summary>有編號卻找不到</summary>
        public bool missing { get; set; }

        /// <summary>它的 AD；新增的還沒有</summary>
        public string no { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>英文全名</summary>
        public string english_name { get; set; } = string.Empty;

        /// <summary>本人信箱</summary>
        public string forward_to { get; set; } = string.Empty;

        /// <summary>說明</summary>
        public string description { get; set; } = string.Empty;

        /// <summary>屬於誰</summary>
        public List<string> parents { get; set; } = [];

        /// <summary>負責人</summary>
        public List<string> managers { get; set; } = [];

        /// <summary>給它的功能</summary>
        public List<string> assets { get; set; } = [];

        /// <summary>網域</summary>
        public string? domain { get; set; }

        /// <summary>要檢查的欄位：name、english_name、forward_to、description、parents、managers</summary>
        public HashSet<string> sent { get; set; } = [];
    }

    /// <summary>對一筆做一件事時畫面送上來的</summary>
    public class ActInput : IPressed
    {
        /// <summary>哪一頁：people、roles、depts</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>哪一筆的編號</summary>
        public int id { get; set; }

        /// <summary>做什麼：ready、join、suspend、delete、restore</summary>
        [StringLength(20)]
        public string action { get; set; } = string.Empty;

        /// <summary>打出來的名稱：停用、刪除人員時要和那一筆的名稱一樣</summary>
        [StringLength(100)]
        public string? name { get; set; }

        /// <summary>加入碼的到期時間；空的是不會過期</summary>
        public DateTimeOffset? expires { get; set; }

        string IPressed.Page => PageName(kind);

        IEnumerable<string> IPressed.Keys => [action];
    }

    /// <summary>寫入的結果：畫面要顯示的那一行字</summary>
    public class Answer
    {
        /// <summary>success、error、warning、info</summary>
        public string kind { get; set; } = "info";

        /// <summary>要顯示的字</summary>
        public string message { get; set; } = string.Empty;

        /// <summary>寫的是哪一筆的編號</summary>
        public int id { get; set; }

        /// <summary>只顯示這一次的字：剛發的加入碼</summary>
        public string? secret { get; set; }

        /// <summary>成功</summary>
        /// <param name="message">要顯示的字</param>
        public static Answer Success(string message) => new() { kind = "success", message = message };

        /// <summary>失敗</summary>
        /// <param name="message">原因</param>
        public static Answer Error(string message) => new() { kind = "error", message = message };
    }

    #endregion
}

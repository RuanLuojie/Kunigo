using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using Models.Service;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>客戶：PM 註冊客戶和潛在客戶、替他開一張新案件；客戶和潛在客戶在同一張清單</summary>
/// <remarks>這一頁照公版：查一頁、儲存、開新案件、刪除和復原、紀錄。
/// 種類只有兩種：PA 是客戶、PPA 是潛在客戶，由 vw_pm 照訂單數算，這裡不寫。
/// 聯絡人、電話、信箱是客戶底下主要聯絡人那一列。刪除寫一列刪除，10 秒內把那一列刪掉就是復原。</remarks>
public class CustomerLogic(PmStore store, ChangeStore changes, AuditStore audit)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "customer";

    /// <summary>來源能選的</summary>
    private static readonly string[] Sources = ["接案平台", "官網洽詢", "自行開發"];

    #region 客戶

    /// <summary>查一頁資料：照查詢區填的條件、表頭點的排序，只拿畫面上那一頁；沒指定排序時新建立的在上面</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_pm> List(PageData.Find find)
    {
        // 條件：現在有的客戶，加上查詢區填的
        var found = store.QueryPmItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_pm.type), "customer"), .. PageData.Terms(find)],
            sort = find.sort ?? nameof(vw_pm.created_at),
            desc = find.sort == null || find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new PageData.Sheet<vw_pm> { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>查紀錄：客戶的紀錄，新的在上面，只拿一頁</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet Log(PageData.LogFind find) =>
        PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, find)));

    /// <summary>儲存：註冊一個、修改一個，或一次改很多個；有任何一個寫不成就全部不寫，回原因</summary>
    /// <param name="input">要寫的每一筆（編號是 0 的是新增；沒送上來的欄位維持原值）</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Save(SaveInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 每一筆：現在的樣子（新增的沒有）、存好之後的樣子
        var drafts = input.rows.Select(row =>
        {
            var fresh = Key(row.id) == "0";
            var held = fresh ? null : store.QueryPmItem("customer", Key(row.id));

            return new Draft
            {
                fresh = fresh,
                held = held,
                name = (row.name ?? held?.name ?? "").Trim(),
                source = (row.source ?? held?.source ?? "").Trim(),
                want = (row.want ?? held?.want ?? "").Trim(),
                budget = (row.budget ?? held?.budget ?? "").Trim(),
                contact = (row.contact ?? held?.contact ?? "").Trim(),
                phone = (row.phone ?? held?.phone ?? "").Trim(),
                email = (row.email ?? held?.email ?? "").Trim(),
                platform_no = (row.platform_no ?? held?.platform_no ?? "").Trim(),
                note = (row.note ?? held?.note ?? "").Trim(),
            };
        }).ToList();

        // 寫不成的原因
        var reasons = drafts.SelectMany(one => new[]
        {
            (when: !one.fresh && one.held == null, text: "這個客戶已經不存在，重新整理後再看"),
            (when: one.name.Length is 0 or > 50, text: "名稱要 1–50 個字"),
            (when: !Sources.Contains(one.source), text: "要選來源"),
            (when: one.want.Length is 0 or > 100, text: "想做的項目要 1–100 個字"),
            (when: one.budget.Length > 50, text: "預算最多 50 個字"),
            (when: one.contact.Length > 100, text: "聯絡人最多 100 個字"),
            (when: one.phone.Length > 30, text: "電話最多 30 個字"),
            (when: one.email.Length > 255, text: "信箱最多 255 個字"),
            (when: one.platform_no.Length > 100, text: "平台上的案件編號最多 100 個字"),
            (when: store.QueryPmItems(new PageQuery.Search { terms = [Is(nameof(vw_pm.type), "customer"), Is(nameof(vw_pm.name), one.name), new PageQuery.Term { field = nameof(vw_pm.id), how = "not", value = string.Concat(one.held?.id) }], take = 1 }).total > 0
                    || drafts.Count(other => other.name == one.name) > 1,
                text: $"已經有「{one.name}」這個客戶"),
        }).Where(one => one.when).Select(one => one.text).Distinct().ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫：客戶那一列從現在的樣子整列帶過來、換上送來的值；聯絡人那一列也一樣，還沒有聯絡人、這次填了才加一列
        var now = DateTime.UtcNow;
        var pairs = drafts.Select(one =>
        {
            var company = Row(one.held?.row_text) ?? new customer { type = "company", is_active = true };
            company.name = one.name;
            company.source = one.source;
            company.want = one.want;
            company.budget = one.budget;
            company.platform_no = one.platform_no;
            company.note = one.note;
            company.updated_at = now;

            var person = Row(one.held?.contact_text) ?? new customer { type = "person", is_primary = true, is_active = true, parent_id = company.id == 0 ? null : company.id, parent = company.id == 0 ? company : null };
            person.name = one.contact;
            person.phone = one.phone;
            person.email = one.email;
            person.updated_at = now;

            return (Draft: one, Company: company, Person: person, Kept: person.id != 0 || one.contact + one.phone + one.email != "");
        }).ToList();
        store.InsertCustomerList([.. pairs.Select(pair => pair.Company), .. pairs.Where(pair => pair.Kept).Select(pair => pair.Person)]);

        // 每一筆記一筆紀錄：新增，或改了哪些欄位
        await audit.InsertEventLogListAsync([.. pairs.Select(pair => PageData.ChangeRow(PageKey, actorNo, pair.Company.id.ToString(), pair.Draft.name, pair.Draft.fresh ? "create" : "update",
            pair.Draft.fresh ? [] :
            [
                new PageData.Change { name = "名稱", from = string.Concat(pair.Draft.held!.name), to = pair.Draft.name },
                new PageData.Change { name = "來源", from = string.Concat(pair.Draft.held.source), to = pair.Draft.source },
                new PageData.Change { name = "想做的項目", from = string.Concat(pair.Draft.held.want), to = pair.Draft.want },
                new PageData.Change { name = "預算", from = string.Concat(pair.Draft.held.budget), to = pair.Draft.budget },
                new PageData.Change { name = "聯絡人", from = string.Concat(pair.Draft.held.contact), to = pair.Draft.contact },
                new PageData.Change { name = "電話", from = string.Concat(pair.Draft.held.phone), to = pair.Draft.phone },
                new PageData.Change { name = "信箱", from = string.Concat(pair.Draft.held.email), to = pair.Draft.email },
                new PageData.Change { name = "平台上的案件編號", from = string.Concat(pair.Draft.held.platform_no), to = pair.Draft.platform_no },
                new PageData.Change { name = "備註", from = string.Concat(pair.Draft.held.note), to = pair.Draft.note },
            ]))], cancellationToken);

        return PageData.Answer.Success(pairs.Count > 1 ? $"已修改 {pairs.Count} 筆" : "已儲存 " + pairs[0].Draft.name, pairs[0].Company.id.ToString(), pairs[0].Draft.name);
    }

    /// <summary>對一個客戶做一件事：開新案件（在案件清單開一張，從確認中開始）、刪除（寫一列「刪了」，10 秒內可以復原）、復原（把「刪了」那一列刪掉）</summary>
    /// <param name="input">哪一個、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(PageData.ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 現在有的那一個；剛刪掉、還能復原的那一列
        var row = store.QueryPmItem("customer", input.id);
        var removed = new[] { store.QueryPmItem("removed", input.id) }.FirstOrDefault(one => one?.undo == true);

        // 做不成的原因
        var reasons = new[]
        {
            (when: input.action is not ("open" or "delete" or "restore"), text: "沒有這個動作"),
            (when: input.action is "open" or "delete" && row == null, text: "這個客戶已經不存在，重新整理後再看"),
            (when: input.action == "open" && row?.open == true, text: "這個客戶已經有一張還沒變成訂單的案件"),
            (when: input.action == "delete" && row != null && row.case_id != null, text: "這個客戶有案件，不能刪除"),
            (when: input.action == "restore" && removed == null, text: "超過 10 秒，無法復原；要用就重新註冊"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 開新案件：開一張服務單，掛在聯絡人身上（沒有聯絡人掛在客戶上），主旨是想做的項目，負責的人是開的人，往來紀錄記一則「開新案件」
        var name = string.Concat((row ?? removed)!.name);
        var opened = new[] { row }.Where(_ => input.action == "open").Select(one => new request
        {
            type = "T",
            channel = "backoffice",
            subject = string.Concat(one!.want),
            party_id = one.party_id,
            owner_no = actorNo,
            data = "{}",
            waiting_back = [],
            messages = JsonSerializer.Serialize(new[] { new { direction = "note", channel = "backoffice", author_no = actorNo, body = "開新案件" } }),
        }).ToList();
        store.InsertRequestList(opened);
        var made = opened.Select(one => store.QueryPmItem("case", one.id.ToString())).FirstOrDefault();

        // 刪除：寫一列「刪了」；復原：把「刪了」那一列刪掉
        store.InsertPmList([.. new[] { row }.Where(_ => input.action == "delete").Select(one => new pm { type = "remove", customer_id = int.Parse(one!.id!), actor_no = actorNo })]);
        store.DeletePmList([.. new[] { removed }.Where(_ => input.action == "restore").Select(one => one!.removed_id.GetValueOrDefault())]);

        // 記一筆紀錄；開新案件的寫開了哪一張
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, input.id, name, input.action,
            [.. new[] { made }.Where(one => one != null).Select(one => new PageData.Change { name = "案件", from = "", to = $"{one!.no} {one.subject}" })])], cancellationToken);

        return PageData.Answer.Success(new Dictionary<string, string>
        {
            ["open"] = $"已開案件 {made?.no}",
            ["delete"] = "已刪除 " + name,
            ["restore"] = "已復原 " + name,
        }[input.action], input.id, name);
    }

    #endregion

    #region 機械動作

    /// <summary>一個「一樣」的條件</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">比什麼</param>
    private static PageQuery.Term Is(string field, string value) =>
        new() { field = field, how = "is", value = value };

    /// <summary>畫面送來的編號換成字；新增的（0）、看不懂的是「0」</summary>
    /// <param name="id">畫面送來的編號</param>
    private static string Key(JsonElement id) => id.ValueKind switch
    {
        JsonValueKind.String => new[] { id.GetString() }.Where(one => !string.IsNullOrEmpty(one)).Select(one => one!).DefaultIfEmpty("0").First(),
        JsonValueKind.Number => id.GetRawText(),
        _ => "0",
    };

    /// <summary>vw_pm 帶回來的一列原值（JSON）換回 customer 的一列，時刻換成 UTC；沒有是空的</summary>
    /// <param name="text">那一列的原值</param>
    private static customer? Row(string? text)
    {
        var row = new[] { text }.Where(one => !string.IsNullOrEmpty(one)).Select(one => JsonSerializer.Deserialize<customer>(one!)).FirstOrDefault();
        new[] { row }.Where(one => one != null).ToList().ForEach(one =>
        {
            one!.created_at = one.created_at.ToUniversalTime();
            one.updated_at = one.updated_at.ToUniversalTime();
        });

        return row;
    }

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

        IEnumerable<string> IPressed.Keys => rows.Select(one => new[] { "edit", "add" }[Convert.ToInt32(one.id.ToString() is "" or "0")]);
    }

    /// <summary>畫面送來的一筆：編號是 0 的是新增；沒送上來的欄位維持原值</summary>
    public class Entry
    {
        /// <summary>那一筆的編號；新增是 0</summary>
        public JsonElement id { get; set; }

        /// <summary>名稱：公司或店的名稱</summary>
        [StringLength(50)]
        public string? name { get; set; }

        /// <summary>來源：從哪裡來的</summary>
        [StringLength(20)]
        public string? source { get; set; }

        /// <summary>想做的項目</summary>
        [StringLength(100)]
        public string? want { get; set; }

        /// <summary>預算</summary>
        [StringLength(50)]
        public string? budget { get; set; }

        /// <summary>聯絡人</summary>
        [StringLength(100)]
        public string? contact { get; set; }

        /// <summary>聯絡人的電話</summary>
        [StringLength(30)]
        public string? phone { get; set; }

        /// <summary>聯絡人的信箱</summary>
        [StringLength(255)]
        public string? email { get; set; }

        /// <summary>平台上的案件編號</summary>
        [StringLength(100)]
        public string? platform_no { get; set; }

        /// <summary>備註</summary>
        public string? note { get; set; }
    }

    /// <summary>儲存時的一筆：現在的樣子和存好之後的樣子</summary>
    private sealed class Draft
    {
        /// <summary>是不是新增</summary>
        public bool fresh { get; set; }

        /// <summary>現在的樣子；新增的、已經不存在的是空的</summary>
        public vw_pm? held { get; set; }

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>來源</summary>
        public string source { get; set; } = string.Empty;

        /// <summary>想做的項目</summary>
        public string want { get; set; } = string.Empty;

        /// <summary>預算</summary>
        public string budget { get; set; } = string.Empty;

        /// <summary>聯絡人</summary>
        public string contact { get; set; } = string.Empty;

        /// <summary>聯絡人的電話</summary>
        public string phone { get; set; } = string.Empty;

        /// <summary>聯絡人的信箱</summary>
        public string email { get; set; } = string.Empty;

        /// <summary>平台上的案件編號</summary>
        public string platform_no { get; set; } = string.Empty;

        /// <summary>備註</summary>
        public string note { get; set; } = string.Empty;
    }

    #endregion
}

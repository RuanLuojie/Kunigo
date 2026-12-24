using System.Linq.Expressions;
using System.Text.Json;
using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>組織與人員：管理員管理人員、角色、部門</summary>
public class OrgLogic(OrgStore store, GrantStore grants, ChangeStore changes)
{
    /// <summary>主體種類：每一頁讀的是哪一種主體</summary>
    private static readonly Dictionary<string, string> Types = new() { ["people"] = "user", ["roles"] = "role", ["depts"] = "organization" };

    /// <summary>畫面用到的欄：人員、角色、部門一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_principal, vw_principal>> Shown = row => new vw_principal
    {
        id = row.id,
        employee_no = row.employee_no,
        name = row.name,
        english_name = row.english_name,
        description = row.description,
        email = row.email,
        forward_to = row.forward_to,
        role_no = row.role_no,
        role_name = row.role_name,
        other_role_nos = row.other_role_nos,
        other_role_names = row.other_role_names,
        org_no = row.org_no,
        org_name = row.org_name,
        manager_nos = row.manager_nos,
        manager_names = row.manager_names,
        asset_codes = row.asset_codes,
        asset_names = row.asset_names,
        role_count = row.role_count,
        user_count = row.user_count,
        device_count = row.device_count,
        level = row.level,
        state = row.state,
        state_name = row.state_name,
        created_text = row.created_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    /// <summary>選項上限：下拉選單一次最多列幾項</summary>
    private const int Most = 1000;

    /// <summary>可以選的主體：表單和查詢區的下拉選單要列的每一個部門、角色、人員</summary>
    public List<vw_principal> Choices() =>
        [.. Types.Values.SelectMany(type => store.QueryPrincipalItems(
            new PageQuery.Search
            {
                terms = [new PageQuery.Term { field = nameof(vw_principal.type), value = type }, new PageQuery.Term { field = nameof(vw_principal.state), how = "not", value = "deleted" }],
                take = Most,
            },
            row => new vw_principal { id = row.id, type = row.type, employee_no = row.employee_no, name = row.name, org_no = row.org_no, org_name = row.org_name, level = row.level, path = row.path }).rows)];

    /// <summary>可以選的功能：角色表單要列的每一個目錄、畫面和按鈕，照功能選單的順序</summary>
    public List<vw_asset_registry> Assets() =>
        [.. grants.QueryGrantItems().Where(row => row.type == "asset" && (row.in_menu == true || row.asset_type == "component"))
            .Select(row => new vw_asset_registry { asset_type = row.asset_type, code = row.code, title = row.title, parent_code = row.parent_code, depth = row.depth })];

    /// <summary>組織一頁：管理員看人員、角色或部門，照查詢區的條件和表頭的排序</summary>
    public PageQuery.Found<vw_principal> List(PageData.Find find) =>
        store.QueryPrincipalItems(PageData.Search(find, Shown,
            new PageQuery.Term { field = nameof(vw_principal.type), value = Types[find.kind] },
            new PageQuery.Term { field = nameof(vw_principal.state), how = "not", value = "deleted" }), Shown);

    /// <summary>組織紀錄：管理員看這一頁的紀錄，可以只看某一筆、照操作人員或名稱查</summary>
    public PageQuery.Found<vw_event_log> Log(string kind, vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(Types[kind], find, skip, take));

    /// <summary>儲存：管理員新增、修改一筆或一次改很多筆，有一筆不行就全部不存並說原因；was 是他打開時看到的，清單只動他改過的那幾筆</summary>
    public PageData.Answer Save(string kind, IReadOnlyList<vw_principal> entries, IReadOnlyList<vw_principal> was)
    {
        var rows = entries.Select(sent =>
        {
            var held = store.QueryPrincipalItem(Types[kind], sent.id.GetValueOrDefault());
            var row = PageData.Row<principal>(held?.row_text);
            row.id = sent.id.GetValueOrDefault();
            row.type = Types[kind];
            row.name = sent.name ?? held?.name;
            row.english_name = sent.english_name ?? held?.english_name;
            row.forward_to = sent.forward_to ?? held?.forward_to;
            row.description = sent.description ?? held?.description;
            row.parent_nos = Parents(row.type, sent, held);
            row.manager_nos = sent.manager_nos ?? held?.manager_nos ?? [];
            row.asset_codes = sent.asset_codes ?? held?.asset_codes ?? [];

            var seen = was.FirstOrDefault(one => one.id == sent.id);
            row.seen = held == null ? null : JsonSerializer.Serialize(new
            {
                asset_codes = (sent.asset_codes == null ? null : seen?.asset_codes) ?? held.asset_codes ?? [],
                manager_nos = (sent.manager_nos == null ? null : seen?.manager_nos) ?? held.manager_nos ?? [],
                parent_nos = Parents(row.type, new vw_principal { role_no = sent.role_no == null ? null : seen?.role_no, other_role_nos = sent.other_role_nos == null ? null : seen?.other_role_nos, org_no = sent.org_no == null ? null : seen?.org_no }, held),
            });

            return row;
        }).ToList();
        store.InsertPrincipalList(rows);

        return PageData.Answer.Success(rows.Count > 1 ? $"已修改 {rows.Count} 筆" : $"已儲存 {rows[0].name}", rows[0].id.ToString());
    }

    /// <summary>歸屬：人員是主要角色和兼任的角色，角色、部門是上面那個部門；沒送的那一格照現在的</summary>
    private static List<string> Parents(string type, vw_principal sent, vw_principal? held) =>
        type == "user"
            ? [string.Concat(sent.role_no ?? held?.role_no), .. sent.other_role_nos ?? held?.other_role_nos ?? []]
            : [string.Concat(sent.org_no ?? held?.org_no)];

    /// <summary>儲存並辦好：管理員新增一位人員，一次辦好，拿到設定連結交給本人；有一步不行就都不做</summary>
    public PageData.Answer SaveReady(string kind, IReadOnlyList<vw_principal> entries)
    {
        using var whole = PageData.Whole();
        var answer = Ready(kind, PageData.Number(Save(kind, entries, []).id));
        whole.Complete();

        return answer;
    }

    /// <summary>辦好：管理員把建立好的人員辦好，拿到設定連結交給本人，本人也收到歡迎信</summary>
    public PageData.Answer Ready(string kind, int id)
    {
        var held = store.QueryPrincipalItem(Types[kind], id);
        store.InsertPrincipalList([new principal { type = "ready", parent_nos = [string.Concat(held?.employee_no)] }]);

        var now = store.QueryPrincipalItem(Types[kind], id)!;
        var answer = PageData.Answer.Success($"已辦好 {now.name}", id.ToString());
        answer.link = now.setup_link!;
        answer.label = $"{now.name} 的設定連結";
        answer.until = now.setup_until_text!;
        return answer;
    }

    /// <summary>發設定連結：管理員替辦好的人員再發一條設定連結</summary>
    public PageData.Answer Join(string kind, int id)
    {
        var held = store.QueryPrincipalItem(Types[kind], id);
        store.InsertPrincipalList([new principal { type = "join", parent_nos = [string.Concat(held?.employee_no)] }]);

        var now = store.QueryPrincipalItem(Types[kind], id)!;
        var answer = PageData.Answer.Success($"已發 {now.name} 的設定連結", id.ToString());
        answer.link = now.setup_link!;
        answer.label = $"{now.name} 的設定連結";
        answer.until = now.setup_until_text!;
        return answer;
    }

    /// <summary>更換密碼：管理員讓人員的舊密碼失效，拿到設定連結讓本人自己設新的</summary>
    public PageData.Answer Password(string kind, int id)
    {
        var held = store.QueryPrincipalItem(Types[kind], id);
        store.InsertPrincipalList([new principal { type = "password", parent_nos = [string.Concat(held?.employee_no)] }]);

        var now = store.QueryPrincipalItem(Types[kind], id)!;
        var answer = PageData.Answer.Success($"已更換 {now.name} 的密碼", id.ToString());
        answer.link = now.setup_link!;
        answer.label = $"{now.name} 的設定連結";
        answer.until = now.setup_until_text!;
        return answer;
    }

    /// <summary>停用的種類：停用、刪除這類按鈕，一種一列，停用的在前</summary>
    public List<vw_principal> Stops() =>
        store.QueryPrincipalItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_principal.type), value = "stop" }], take = Most },
            row => new vw_principal { code = row.code, name = row.name, state = row.state, icon = row.icon, warn = row.warn }).rows;

    /// <summary>停用、刪除：管理員照選的那一種停用一位人員、角色或部門</summary>
    public PageData.Answer Stop(string kind, int id, string? stop, string? name)
    {
        var way = Stops().FirstOrDefault(row => row.code == stop);
        if (way == null)
        {
            return PageData.Answer.Gone();
        }

        var held = store.QueryPrincipalItem(Types[kind], id);
        store.InsertPrincipalList([new principal { type = way.code!, parent_nos = [string.Concat(held?.employee_no)], name = name }]);

        return PageData.Answer.Success($"已{way.name} {held!.name}", id.ToString());
    }

    /// <summary>復原：管理員收回剛才的停用、刪除</summary>
    public PageData.Answer Restore(string kind, int id)
    {
        var held = store.QueryPrincipalItem(Types[kind], id);
        store.DeletePrincipalList([(held?.stopped_id).GetValueOrDefault()]);

        return PageData.Answer.Success($"已復原 {held!.name}", id.ToString());
    }
}

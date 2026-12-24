using System.Linq.Expressions;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>客戶：PM 註冊客戶和潛在客戶、替他開一張新案件；客戶和潛在客戶在同一張清單</summary>
public class CustomerLogic(PmStore store, ChangeStore changes)
{
    /// <summary>紀錄頁代號：客戶的紀錄在 vw_event_log 的 page</summary>
    private const string PageKey = "customer";

    /// <summary>畫面用到的欄：客戶一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_pm, vw_pm>> Shown = row => new vw_pm
    {
        id = row.id,
        name = row.name,
        kind = row.kind,
        source = row.source,
        want = row.want,
        budget = row.budget,
        budget_low = row.budget_low,
        budget_high = row.budget_high,
        contact = row.contact,
        phone = row.phone,
        email = row.email,
        platform_no = row.platform_no,
        note = row.note,
        cases_text = row.cases_text,
        found_text = row.found_text,
        open = row.open,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 客戶

    /// <summary>客戶一頁：PM 看客戶，照查詢區的條件和表頭的排序，沒指定排序時新建立的在上面</summary>
    public PageQuery.Found<vw_pm> List(PageData.Find find) =>
        store.QueryPmItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_pm.type), value = "customer" }), Shown);

    /// <summary>客戶的來源：表單和查詢區的下拉選單要列的每一種，照加進來的順序</summary>
    public List<vw_customer> Sources() =>
        store.QueryCustomerSources();

    /// <summary>客戶紀錄：PM 看客戶的紀錄，新的在上面</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>儲存：PM 註冊、修改一個或一次改很多個客戶，有一個不行就全部不存並說原因</summary>
    public PageData.Answer Save(IReadOnlyList<vw_pm> sent)
    {
        var people = sent.Select(row =>
        {
            var held = store.QueryPmItem("customer", string.Concat(row.id));
            var company = PageData.Row<customer>(held?.row_text);
            company.id = PageData.Number(row.id);
            company.type = "company";
            company.is_active = true;
            company.name = string.Concat(row.name ?? held?.name).Trim();
            company.source = row.source ?? held?.source;
            company.want = (row.want ?? held?.want)?.Trim();
            company.budget = (row.budget ?? held?.budget)?.Trim();
            company.platform_no = (row.platform_no ?? held?.platform_no)?.Trim();
            company.note = (row.note ?? held?.note)?.Trim();

            var person = PageData.Row<customer>(held?.contact_text);
            person.type = "person";
            person.is_active = true;
            person.is_primary = true;
            person.parent = company;
            person.name = string.Concat(row.contact ?? held?.contact).Trim();
            person.phone = (row.phone ?? held?.phone)?.Trim();
            person.email = (row.email ?? held?.email)?.Trim();

            return person;
        }).ToList();
        store.InsertCustomerList([.. people.Select(one => one.parent!), .. people]);
        var saved = people[0].parent!;

        return PageData.Answer.Success(people.Count > 1 ? $"已修改 {people.Count} 筆" : "已儲存 " + saved.name, saved.id.ToString(), saved.name);
    }

    /// <summary>儲存並開案件：PM 註冊一個客戶，一次在案件清單替他開一張洽詢；有一步不行就都不做</summary>
    public PageData.Answer SaveOpen(IReadOnlyList<vw_pm> sent, string actorNo)
    {
        using var whole = PageData.Whole();
        var saved = Save(sent);
        var opened = Open(PageData.Number(saved.id), actorNo);
        whole.Complete();
        opened.message = $"{saved.message}，{opened.message}";

        return opened;
    }

    /// <summary>開新案件：PM 替客戶在案件清單開一張洽詢，負責的是開的人</summary>
    public PageData.Answer Open(int id, string actorNo)
    {
        var row = store.QueryPmItem("customer", id.ToString());
        var opened = new request
        {
            type = "T",
            party_id = row?.party_id,
            owner_no = actorNo,
        };
        store.InsertRequestList([opened]);
        var made = store.QueryPmItem("case", opened.id.ToString())!;

        var answer = PageData.Answer.Success($"已開案件 {made.no}", id.ToString(), row!.name);
        answer.made = made.id;

        return answer;
    }

    /// <summary>刪除：PM 刪掉一個客戶，馬上按復原拿得回來</summary>
    public PageData.Answer Delete(int id, string actorNo)
    {
        store.InsertPmList([new pm { type = "remove", customer_id = id, actor_no = actorNo }]);
        var name = store.QueryPmItem("removed", id.ToString())!.name;

        return PageData.Answer.Success("已刪除 " + name, id.ToString(), name);
    }

    /// <summary>復原刪除：PM 收回剛才的刪除</summary>
    public PageData.Answer Restore(int id)
    {
        store.DeletePmList([(store.QueryPmItem("removed", id.ToString())?.removed_id).GetValueOrDefault()]);
        var name = store.QueryPmItem("customer", id.ToString())!.name;

        return PageData.Answer.Success("已復原 " + name, id.ToString(), name);
    }

    #endregion
}

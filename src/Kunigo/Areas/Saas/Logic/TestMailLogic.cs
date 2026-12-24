using System.Linq.Expressions;
using System.Text.Json.Nodes;
using Models.Shared;
using Kunigo.Areas.Saas.Client;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>註冊用信箱：管理員在子網域上開收信位址交給同事，拿去外面的網站註冊、收驗證信</summary>
public class TestMailLogic(TestMailStore store, SettingsStore settings, CloudflareClient cloudflare, ChangeStore changes)
{
    /// <summary>紀錄頁代號：註冊用信箱的紀錄在 vw_event_log 的 page</summary>
    private const string PageKey = "mailbox";

    /// <summary>畫面用到的欄：註冊用信箱一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_address, vw_address>> Shown = row => new vw_address
    {
        id = row.id,
        email = row.email,
        local_part = row.local_part,
        sub = row.sub,
        zone = row.zone,
        note = row.note,
        employee_no = row.employee_no,
        name = row.name,
        state = row.state,
        state_text = row.state_text,
        created_text = row.created_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 註冊用信箱

    /// <summary>使用人：管理員開信箱時可以選的每一個人</summary>
    public List<vw_address> People() =>
        store.QueryMailboxItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_address.type), value = "person" }], take = 10000 }, row => new vw_address { id = row.id, employee_no = row.employee_no, name = row.name, email = row.email }).rows;

    /// <summary>網域：管理員開信箱時可以選的 Cloudflare 上的網域；還沒連接是零筆</summary>
    public async Task<List<string>> Zones(CancellationToken cancellationToken)
    {
        var edge = settings.QueryConnectionItem("cloudflare");
        var read = edge.usable == true ? await cloudflare.Get(edge.url!, edge.secret!, $"/zones?account.id={edge.cf_account_id}&per_page=50&order=name", cancellationToken) : null;

        return [.. (read?["result"] as JsonArray ?? []).Select(one => one!["name"]!.GetValue<string>())];
    }

    /// <summary>信箱一頁：管理員看信箱，照查詢區的條件和表頭的排序，沒指定排序時新的在上面</summary>
    public PageQuery.Found<vw_address> List(PageData.Find find) =>
        store.QueryMailboxItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_address.type), value = "mailbox" }), Shown);

    /// <summary>信箱紀錄：管理員看註冊用信箱的紀錄，新的在上面</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>儲存：管理員新增、修改一個或一次改很多個信箱，有一個不行就全部不存並說原因</summary>
    public PageData.Answer Save(IReadOnlyList<vw_address> sent, string actorNo)
    {
        var rows = sent.Select(row =>
        {
            var held = store.QueryMailboxItem(row.id.GetValueOrDefault());

            return new address
            {
                id = row.id.GetValueOrDefault(),
                type = "mailbox",
                domain = held?.domain ?? $"{row.sub?.Trim()}.{row.zone?.Trim()}",
                local_part = held?.local_part ?? row.local_part?.Trim(),
                employee_no = row.employee_no ?? held?.employee_no,
                note = row.note ?? held?.note,
                actor_no = actorNo,
            };
        }).ToList();
        store.InsertAddressList(rows);

        var saved = store.QueryMailboxItem(rows[0].id)!;

        return PageData.Answer.Success(rows.Count > 1 ? $"已修改 {rows.Count} 筆" : "已儲存 " + saved.email, string.Concat(saved.id), saved.email);
    }

    /// <summary>刪除：管理員收回一個收信位址，10 秒內可以復原</summary>
    public PageData.Answer Delete(Guid id, string actorNo)
    {
        var row = store.QueryMailboxItem(id);
        store.InsertAddressList([new address { type = "mailbox_delete", domain = string.Concat(row?.domain), local_part = row?.local_part, employee_no = row?.employee_no, note = row?.note, actor_no = actorNo }]);

        return PageData.Answer.Success("已刪除 " + row!.email, id.ToString(), row.email);
    }

    /// <summary>復原刪除：管理員收回剛才的刪除</summary>
    public PageData.Answer Restore(Guid id)
    {
        var removed = store.QueryMailboxItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_address.type), value = "removed" }, new PageQuery.Term { field = nameof(vw_address.box_id), value = id.ToString() }], take = 1 }, row => new vw_address { id = row.id, email = row.email }).rows.FirstOrDefault();
        store.DeleteAddressList([(removed?.id).GetValueOrDefault()]);

        return PageData.Answer.Success("已復原 " + removed!.email, id.ToString(), removed.email);
    }

    #endregion
}

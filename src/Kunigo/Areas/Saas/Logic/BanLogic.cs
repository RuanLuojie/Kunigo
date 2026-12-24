using System.Linq.Expressions;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>黑名單：還擋著的每一筆，手動新增、改到期時間、解除</summary>
public class BanLogic(BanStore store, ChangeStore changes, BrandStore brands)
{
    /// <summary>紀錄頁代號：黑名單的紀錄在 vw_event_log 的 page</summary>
    private const string PageKey = "block";

    /// <summary>畫面用到的欄：黑名單一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_block_list, vw_block_list>> Shown = row => new vw_block_list
    {
        id = row.id,
        type = row.type,
        type_text = row.type_text,
        value = row.value,
        value_text = row.value_text,
        reason = row.reason,
        expires_wall = row.expires_wall,
        expires_text = row.expires_text,
        place_text = row.place_text,
        count_text = row.count_text,
        blocked_count = row.blocked_count,
        created_text = row.created_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 黑名單

    /// <summary>黑名單一頁：管理員看還擋著的，照查詢區的條件和表頭的排序，沒指定排序時快到期的在上面</summary>
    public PageQuery.Found<vw_block_list> List(PageData.Find find) =>
        store.QueryBlockItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_block_list.state), value = "blocked" }), Shown);

    /// <summary>黑名單紀錄：管理員看黑名單的紀錄，新的在上面</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>儲存：管理員新增一筆、改到期時間或一次改很多筆，有一筆不行就全部不存並說原因</summary>
    public PageData.Answer Save(IReadOnlyList<vw_block_list> sent, string actorNo)
    {
        var rows = sent.Select(row =>
        {
            var held = store.QueryBlockItem(row.id.GetValueOrDefault());
            var wall = row.expires_wall ?? held?.expires_wall ?? "";

            return new block_list
            {
                block_id = held?.id,
                type = string.Concat(row.type ?? held?.type),
                value = string.Concat(row.value ?? held?.value),
                reason = "手動",
                blocked_by = actorNo,
                expires_at = wall == "" ? null : brands.QueryWallAt(wall),
            };
        }).ToList();
        store.InsertBlockListList(rows);

        var saved = store.QueryBlockItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_block_list.last_id), how = "is", value = string.Concat(rows[0].id) }], take = 1 }).rows[0];

        return PageData.Answer.Success(rows.Count > 1 ? $"已修改 {rows.Count} 筆" : "已儲存 " + saved.value_text, string.Concat(saved.id), saved.value_text);
    }

    /// <summary>解除：管理員放行一筆被擋的，10 秒內可以復原</summary>
    public PageData.Answer Lift(int id, string actorNo)
    {
        store.InsertBlockListList([new block_list { block_id = id, type = "", value = "", reason = "解除", blocked_by = actorNo }]);

        var name = store.QueryBlockItem(id)!.value_text!;

        return PageData.Answer.Success("已解除 " + name, id.ToString(), name);
    }

    /// <summary>復原解除：管理員收回剛才的解除，繼續擋</summary>
    public PageData.Answer Restore(int id, string actorNo)
    {
        store.InsertBlockListList([new block_list { block_id = id, type = "", value = "", reason = "復原", blocked_by = actorNo }]);

        var name = store.QueryBlockItem(id)!.value_text!;

        return PageData.Answer.Success("已復原 " + name, id.ToString(), name);
    }

    #endregion
}

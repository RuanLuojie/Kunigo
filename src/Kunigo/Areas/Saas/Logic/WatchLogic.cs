using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>監控台：管理員看現在的狀況和哪裡要注意</summary>
public class WatchLogic(WatchStore store)
{
    #region 監控台

    /// <summary>現在的功能：管理員選的時間範圍和功能，沒選或選的不在了是預設的那一種</summary>
    public vw_watch OpenPart(string? range, string? part)
    {
        var rows = store.QueryWatchItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_watch.type), how = "in", value = "range part" }], take = 1000 }).rows;
        var at = rows.Where(row => row.type == "range" && row.range == range).Concat(rows.Where(row => row.type == "range" && row.is_default == true)).First();

        return rows.Where(row => row.type == "part" && row.range == at.range && row.part == part).Concat(rows.Where(row => row.type == "part" && row.range == at.range && row.is_default == true)).First();
    }

    /// <summary>監控台內容：管理員看能選的時間範圍和功能、一種功能的每一件事或一筆注意事項的細節、處理頁面</summary>
    public List<vw_watch> OpenBoard(vw_watch now, string? id)
    {
        var picks = store.QueryWatchItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_watch.type), how = "in", value = "range part place" }], take = 1000 }).rows;
        var own = new[] { new PageQuery.Term { field = nameof(vw_watch.range), value = now.range! }, new PageQuery.Term { field = nameof(vw_watch.part), value = now.part! } };
        var details = id == null ? [] : store.QueryWatchItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_watch.type), value = "detail" }, new PageQuery.Term { field = nameof(vw_watch.id), value = id }, .. own], take = 1 }).rows;
        var tiles = details.Count > 0 || now.level == "off" ? [] : store.QueryWatchItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_watch.type), value = "tile" }, .. own], take = 100 }).rows;

        return
        [
            .. picks.Where(row => row.type == "range"),
            .. picks.Where(row => row.type == "part" && row.range == now.range),
            .. picks.Where(row => row.type == "place" && row.part == now.part),
            .. details,
            .. tiles,
        ];
    }

    /// <summary>注意事項：管理員一頁一頁看一種功能的注意事項，頁碼超過時是最後一頁</summary>
    public PageQuery.Found<vw_watch> OpenEvents(vw_watch now, int page)
    {
        const int take = 5;

        return store.QueryWatchItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_watch.type), value = "event" }, new PageQuery.Term { field = nameof(vw_watch.range), value = now.range! }, new PageQuery.Term { field = nameof(vw_watch.part), value = now.part! }],
            skip = Math.Clamp(page - 1, 0, Math.Max(now.total.GetValueOrDefault() - 1, 0) / take) * take,
            take = take,
        });
    }

    #endregion
}

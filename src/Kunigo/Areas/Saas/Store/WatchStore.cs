using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>監控台唯一碰資料庫的型別：讀 vw_watch</summary>
public class WatchStore(SharedDbContext events)
{
    #region 專用查詢方法

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一段</summary>
    public PageQuery.Found<vw_watch> QueryWatchItems(PageQuery.Search search) =>
        PageQuery.Find(events.vw_watches, search);

    #endregion
}

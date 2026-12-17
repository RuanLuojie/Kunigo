using Models.Event;

namespace Kunigo.Areas.Saas.Store;

/// <summary>畫面上的紀錄唯一讀資料庫的型別：讀 event 庫的 vw_change</summary>
/// <remarks>紀錄是 event_log 的 change 列，寫入走 event_log 自己的寫入（Security/Audit/AuditStore）。</remarks>
public class ChangeStore(EventDbContext events)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一筆紀錄；沒有是空的</summary>
    /// <param name="id">那一筆紀錄的編號</param>
    public vw_change? QueryChangeItem(long id) =>
        events.vw_changes.FirstOrDefault(row => row.id == id);

    /// <summary>列表：對得上每一個條件的紀錄，照指定的欄排好，只拿其中一頁</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆</param>
    public PageQuery.Found<vw_change> QueryChangeItems(PageQuery.Search search) =>
        PageQuery.Find(events.vw_changes, search);

    #endregion
}

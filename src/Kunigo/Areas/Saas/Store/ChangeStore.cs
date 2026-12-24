using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>畫面上的紀錄唯一讀資料庫的型別：讀 vw_event_log 的 change 列</summary>
public class ChangeStore(SharedDbContext events)
{
    #region 統一的查詢來源

    /// <summary>查詢來源：vw_event_log 裡改動的那幾列</summary>
    private IQueryable<vw_event_log> ValidRows => events.vw_event_logs.Where(row => row.type == "change");

    #endregion

    #region 專用查詢方法

    /// <summary>列表：對得上每一個條件的紀錄，照指定的欄排好，只拿其中一頁；只拿畫面上寫的幾欄</summary>
    public PageQuery.Found<vw_event_log> QueryChangeItems(PageQuery.Search search) =>
        PageQuery.Find(ValidRows, search, row => new vw_event_log
        {
            created_text = row.created_text,
            actor_text = row.actor_text,
            device_text = row.device_text,
            action_name = row.action_name,
            target_name = row.target_name,
            notes = row.notes,
        });

    #endregion
}

using Models.Edge;

namespace Kunigo.EdgeJob.Block;

/// <summary>黑名單資料存取：edge 庫的 vw_block_edge（本體在 event 庫）（黑名單交給 Cloudflare 的形狀：items、rule、wake）</summary>
public class BlockStore(EdgeDbContext db)
{
    #region 統一的查詢來源

    /// <summary>黑名單交給 Cloudflare 的形狀，一種一列</summary>
    private IQueryable<vw_block_edge> ValidRows => db.vw_block_edges;

    #endregion

    #region 專用查詢方法

    /// <summary>每一種：items＝IP 清單的全部項目；rule＝擋人規則的條件；wake＝下一筆到期的時刻（沒有就沒有這一列）</summary>
    public List<vw_block_edge> QueryBlockEdgeItems() => [.. ValidRows];

    /// <summary>其中一種；沒有是空的</summary>
    /// <param name="type">items、rule、wake</param>
    public vw_block_edge? QueryBlockEdgeItem(string type) =>
        ValidRows.FirstOrDefault(row => row.type == type);

    #endregion
}

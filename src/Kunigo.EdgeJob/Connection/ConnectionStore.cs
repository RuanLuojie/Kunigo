using Models.Edge;

namespace Kunigo.EdgeJob.Connection;

/// <summary>連線資訊資料存取：edge 庫的 vw_connection（Cloudflare 一列，權杖已解開）</summary>
/// <remarks>每一輪都重讀：管理員在 Kunigo 的管理畫面改了，存了就生效，不用重啟。</remarks>
public class ConnectionStore(EdgeDbContext db)
{
    #region 統一的查詢來源

    /// <summary>每一個外面服務的連線資訊</summary>
    private IQueryable<vw_connection> ValidRows => db.vw_connections;

    #endregion

    #region 專用查詢方法

    /// <summary>一個服務的連線資訊；沒有那一列是空的</summary>
    /// <param name="type">哪一個服務：cloudflare</param>
    public vw_connection? QueryConnectionItem(string type) =>
        ValidRows.FirstOrDefault(row => row.type == type);

    /// <summary>每一個服務的連線資訊</summary>
    public List<vw_connection> QueryConnectionItems() => [.. ValidRows];

    #endregion
}

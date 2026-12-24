using Models.Shared;

namespace Kunigo.EdgeJob.Connection;

/// <summary>連線資訊資料存取：讀 vw_connection，換新的權杖存回去</summary>
public class ConnectionStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>連線資訊：拿出一個外面服務（例：cloudflare）的網址、權杖、連接的狀態</summary>
    public vw_connection? QueryConnectionItem(string type) =>
        db.vw_connections.FirstOrDefault(row => row.type == type);

    /// <summary>連線資訊：列出每一個外面服務的</summary>
    public List<vw_connection> QueryConnectionItems() => [.. db.vw_connections];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>connection 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換；沒送新的權杖就留著原本的）</summary>
    public void InsertConnectionList(IReadOnlyList<connection> rows)
    {
        try
        {
            db.connections.UpdateRange(rows);
            db.SaveChanges();
        }
        finally
        {
            db.ChangeTracker.Clear();
        }
    }

    #endregion
}

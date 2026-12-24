using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Security.Ticket;

/// <summary>登入資料：讀 vw_access_key、寫 access_key</summary>
public class AccessStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>一列登入資料：用種類和編號找那一列</summary>
    public List<vw_access_key> QueryItem(string type, string code) =>
        [.. db.vw_access_keys.Where(row => row.type == type && row.code == code)];

    /// <summary>登入資料列表：一種列的每一列，新的在前，可以只看某個信箱的</summary>
    public List<vw_access_key> QueryItems(string type, string? email) =>
        [.. db.vw_access_keys.Where(row => row.type == type && (email == null || row.email == email)).OrderByDescending(row => row.id)];

    #endregion

    #region 資料庫函式

    /// <summary>還有人在用：這台裝置的閒置時間從現在重新算（access_key.keep_alive）</summary>
    public void KeepAlive() =>
        db.Database.ExecuteSql($"SELECT access_key.keep_alive()");

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫登入事件：把登入、核准、撤銷記進 access_key</summary>
    public void InsertAccessKeyList(IReadOnlyList<access_key> rows)
    {
        db.access_keys.UpdateRange(rows);
        db.SaveChanges();
    }

    #endregion
}

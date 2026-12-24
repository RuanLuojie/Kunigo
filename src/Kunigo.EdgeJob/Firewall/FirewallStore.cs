using Models.Shared;

namespace Kunigo.EdgeJob.Firewall;

/// <summary>防火牆資料存取：讀 vw_firewall，寫 firewall</summary>
public class FirewallStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>該放的：現在該放上 Cloudflare 的，排最前面的那一樣</summary>
    public vw_firewall? QueryDueItem() =>
        db.vw_firewalls.Where(row => row.due == true).OrderBy(row => row.position).ThenBy(row => row.code).FirstOrDefault();

    /// <summary>單一：一種只有一列的（例：wake）</summary>
    public vw_firewall? QueryFirewallItem(string type) =>
        db.vw_firewalls.FirstOrDefault(row => row.type == type);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>firewall 的寫入：把這幾列加進去</summary>
    public void InsertFirewallList(IReadOnlyList<firewall> rows)
    {
        try
        {
            db.firewalls.AddRange(rows);
            db.SaveChanges();
        }
        finally
        {
            db.ChangeTracker.Clear();
        }
    }

    #endregion
}

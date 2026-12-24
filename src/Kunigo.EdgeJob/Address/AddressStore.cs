using Models.Shared;

namespace Kunigo.EdgeJob.Address;

/// <summary>收信位址資料存取：讀 vw_address、寫 address</summary>
public class AddressStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>單一：一種裡排最前面的那一列（例：todo 是下一筆要交給 Cloudflare 的）</summary>
    public vw_address? QueryAddressItem(string type) =>
        db.vw_addresses.Where(row => row.type == type).OrderBy(row => row.position).FirstOrDefault();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>address 的寫入：把這幾列加進去</summary>
    public void InsertAddressList(IReadOnlyList<address> rows)
    {
        try
        {
            db.addresses.AddRange(rows);
            db.SaveChanges();
        }
        finally
        {
            db.ChangeTracker.Clear();
        }
    }

    #endregion
}

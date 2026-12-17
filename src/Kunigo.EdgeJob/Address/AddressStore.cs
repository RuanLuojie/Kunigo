using Models.Edge;

namespace Kunigo.EdgeJob.Address;

/// <summary>收信位址資料存取：edge 庫的 vw_address（要交給 Cloudflare 的每一筆），寫 address（寫過的一筆和 Cloudflare 的回覆）</summary>
public class AddressStore(EdgeDbContext db)
{
    #region 統一的查詢來源

    /// <summary>要交給 Cloudflare 的每一筆</summary>
    private IQueryable<vw_address> ValidRows => db.vw_addresses;

    #endregion

    #region 專用查詢方法

    /// <summary>要交給 Cloudflare 的每一筆，照先後（同一刻先登記本人信箱再建轉寄規則）</summary>
    public List<vw_address> QueryAddressItems() =>
        [.. ValidRows.OrderBy(row => row.created_at).ThenBy(row => row.type)];

    /// <summary>一個要交給 Cloudflare 的收信位址；已經有回覆的是空的</summary>
    /// <param name="id">這一筆的編號</param>
    public vw_address? QueryAddressItem(Guid id) =>
        ValidRows.FirstOrDefault(row => row.id == id);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>address 唯一的寫入：編號指得到的列整列換成送來的值（建立時刻不動），編號是空的新增</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertAddressList(IReadOnlyList<address> rows)
    {
        var ids = rows.Where(row => row.id != Guid.Empty).Select(row => row.id).ToList();
        var held = db.addresses.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        foreach (var pair in held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)))
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        }

        // 編號是空的是新的
        db.addresses.AddRange(rows.Where(row => row.id == Guid.Empty));

        db.SaveChanges();
    }

    #endregion
}

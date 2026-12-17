using Microsoft.EntityFrameworkCore;
using Models.Mail;

namespace Kunigo.Areas.Saas.Store;

/// <summary>公司資料：唯一碰 mail 庫 brand 的型別</summary>
public class BrandStore(MailDbContext mail)
{
    #region 專用查詢方法

    /// <summary>單一：公司資料（第一列）；還沒建是空的</summary>
    public vw_brand? QueryBrand() =>
        mail.vw_brands.OrderBy(row => row.id).FirstOrDefault();

    /// <summary>列表：每一列公司資料</summary>
    public List<vw_brand> QueryBrands() =>
        [.. mail.vw_brands.OrderBy(row => row.id)];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>brand 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertBrandList(IReadOnlyList<brand> rows)
    {
        foreach (var row in rows)
        {
            var entry = mail.Entry(row);
            entry.State = new[] { EntityState.Added, EntityState.Modified }[Convert.ToInt32(row.id > 0)];
            new[] { entry.Property(one => one.created_at) }.Where(_ => row.id > 0).ToList().ForEach(one => one.IsModified = false);
        }

        mail.SaveChanges();
    }

    #endregion
}

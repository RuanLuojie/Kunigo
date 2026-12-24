using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Store;

/// <summary>公司資料：唯一碰資料庫 brand 的型別</summary>
public class BrandStore(SharedDbContext shared)
{
    #region 專用查詢方法

    /// <summary>單一：寄信和畫面用的那一列公司資料（vw_brand 只列這一列）；還沒建是空的</summary>
    public vw_brand? QueryBrandItem() =>
        shared.vw_brands.SingleOrDefault();

    /// <summary>時刻：把人員照公司時區填的日期時間換成那個時刻（brand.at_wall）</summary>
    public DateTime QueryWallAt(string wall) =>
        shared.Database.SqlQuery<DateTime>($"SELECT brand.at_wall({wall}) AS \"Value\"").AsEnumerable().First();

    /// <summary>列表：能選的每一個時區（brand.time_zones）</summary>
    public List<SettingsLogic.Zone> QueryZoneItems() =>
        [.. shared.Database.SqlQuery<SettingsLogic.Zone>($"SELECT name, offset_text FROM brand.time_zones()")];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>brand 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    public void InsertBrandList(IReadOnlyList<brand> rows)
    {
        shared.brands.UpdateRange(rows);
        shared.SaveChanges();
    }

    #endregion
}

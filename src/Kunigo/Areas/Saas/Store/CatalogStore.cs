using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>目錄管理唯一寫資料庫的型別：寫 asset_registry</summary>
public class CatalogStore(SharedDbContext access)
{
    #region 基本 CRUD 操作

    /// <summary>asset_registry 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）；新增的寫好後帶著編號</summary>
    public void InsertAssetRegistryList(IReadOnlyList<asset_registry> rows)
    {
        access.asset_registries.UpdateRange(rows);
        access.SaveChanges();
    }

    /// <summary>上移、下移：一項在同一層移一個，順序由資料庫照現在的算；step 小於 0 是往前</summary>
    public void MoveAssetRegistry(int id, int step) =>
        access.Database.ExecuteSql($"SELECT asset_registry.move_asset({id}, {step})");

    /// <summary>拖曳放下：一項放到另一項上，放在哪裡由資料庫算</summary>
    public void DropAssetRegistry(int id, int target) =>
        access.Database.ExecuteSql($"SELECT asset_registry.drop_asset({id}, {target})");

    /// <summary>移除：打出的名稱對了，一項和它底下每一層一起刪，回它的名稱</summary>
    public string RemoveAssetRegistry(int id, string? name) =>
        access.Database.SqlQuery<string>($"SELECT asset_registry.remove_asset({id}, {name}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

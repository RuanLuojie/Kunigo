using Microsoft.EntityFrameworkCore;
using Models.Access;
using Models.Person;

namespace Kunigo.Areas.Saas.Store;

/// <summary>目錄管理唯一碰資料庫的型別：讀 access 庫的 vw_grant（catalog 那一種），寫 asset_registry；授權跟著換代碼時叫 person 庫的函式</summary>
/// <remarks>每個人的功能選單、能進的網址都照 vw_grant 算，這裡寫進去下一個請求就照新的；catalog 那幾列不屬於任何帳號，條件寫上帳號是空的，資料庫才不會把每個人的授權都算一遍。</remarks>
public class CatalogStore(AccessDbContext access, PersonDbContext person)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一項（模組、群組、頁、按鈕）；沒有是空的</summary>
    /// <param name="assetId">asset_registry 的編號</param>
    public vw_grant? QueryGrantItem(int assetId) =>
        access.vw_grants.FirstOrDefault(row => row.account_id == null && row.type == "catalog" && row.asset_id == assetId);

    /// <summary>列表：整份目錄（每一個模組、群組、頁、按鈕，含停用的），照功能選單的順序</summary>
    public List<vw_grant> QueryGrantItems() =>
        [.. access.vw_grants
            .Where(row => row.account_id == null && row.type == "catalog")
            .OrderBy(row => row.seat)];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>asset_registry 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）；新增的寫好後帶著編號</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertAssetRegistryList(IReadOnlyList<asset_registry> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = access.asset_registries.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            access.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            access.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        access.asset_registries.AddRange(rows.Where(row => row.id == 0));

        access.SaveChanges();
    }

    /// <summary>asset_registry 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeleteAssetRegistryList(IReadOnlyList<int> ids) =>
        access.asset_registries.Where(row => ids.Contains(row.id)).ExecuteDelete();

    /// <summary>組織、角色、人員拿到的功能代碼換成新的或拿掉（person 庫的 principal.replace_asset_codes）；回改了幾列</summary>
    /// <param name="oldCodes">原本的代碼</param>
    /// <param name="newCodes">同一個位置換成的代碼；空的是拿掉</param>
    public int ReplaceAssetCodes(IReadOnlyList<string> oldCodes, IReadOnlyList<string?> newCodes) =>
        person.Database.SqlQuery<int>($"SELECT principal.replace_asset_codes({oldCodes.ToArray()}, {newCodes.ToArray()}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

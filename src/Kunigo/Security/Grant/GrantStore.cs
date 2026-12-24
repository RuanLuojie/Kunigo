using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Security.Grant;

/// <summary>授權資料存取：vw_asset_registry（登入的那一位，由連線設定 app.account_id 決定），與能不能進網址、能不能按（asset_registry 的 can_enter、denied、refused）</summary>
public class GrantStore(SharedDbContext db)
{
    /// <summary>held：這一次請求查過的授權列</summary>
    private List<vw_asset_registry>? held;

    /// <summary>denied：這一次請求查過的每一個畫面不能按的按鈕</summary>
    private readonly Dictionary<string, List<string>> denied = [];

    #region 專用查詢方法

    /// <summary>授權列：登入那一位的每一列授權、他的首頁，和目錄管理的每一項（catalog）</summary>
    public List<vw_asset_registry> QueryGrantItems() =>
        held ??= [.. db.vw_asset_registries.Where(row => row.type != "holder")];

    /// <summary>項目設定：目錄管理的一項、它的每一顆按鈕、每一個目錄、每一個角色能不能用它，照這個順序；沒給編號的是第一個畫面</summary>
    public List<vw_asset_registry> QueryCatalogItems(int? id) =>
        [.. db.vw_asset_registries
            .Select(row => new { row, at = id ?? db.vw_asset_registries.Where(one => one.type == "catalog" && one.asset_type == "page").OrderBy(one => one.seat).Select(one => one.asset_id).First() })
            .Where(one => (one.row.type == "catalog" && (one.row.asset_id == one.at || one.row.page_id == one.at || one.row.asset_type == "module" || one.row.asset_type == "group")) || (one.row.type == "holder" && one.row.asset_id == one.at))
            .OrderBy(one => one.row.type).ThenByDescending(one => one.row.asset_type != "component" && one.row.asset_id == one.at).ThenBy(one => one.row.seat)
            .Select(one => one.row)];

    /// <summary>單一：目錄管理的一個目錄或畫面，現在的樣子</summary>
    public vw_asset_registry? QueryCatalogItem(int id) =>
        db.vw_asset_registries.FirstOrDefault(row => row.type == "catalog" && row.asset_type != "component" && row.asset_id == id);

    /// <summary>單一：登入的那一位能不能進這個網址（資料庫判斷）</summary>
    public bool QueryEntry(string? controller, string? action) =>
        db.Database.SqlQuery<bool>($"SELECT asset_registry.can_enter({controller}, {action}) AS \"Value\"").AsEnumerable().First();

    /// <summary>不能按的按鈕：登入的那一位在一個畫面不能按的按鈕代號（資料庫判斷）</summary>
    public List<string> QueryDeniedItems(string? controller, string? action) =>
        denied.TryGetValue($"{controller}/{action}", out var known) ? known : denied[$"{controller}/{action}"] = [.. db.Database.SqlQuery<string>($"SELECT d AS \"Value\" FROM asset_registry.denied({controller}, {action}) AS d")];

    /// <summary>按鈕授權：這幾個動作裡有沒有登入的那一位不能做的（資料庫判斷）</summary>
    public bool QueryRefused(string? controller, string? action, string[] keys) =>
        db.Database.SqlQuery<bool>($"SELECT asset_registry.refused({controller}, {action}, {keys}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

using Models.Shared;

namespace Kunigo.Security.Grant;

/// <summary>授權：登入那一位看得到的畫面元素、功能選單和能按的按鈕</summary>
public class GrantLogic(GrantStore store)
{
    /// <summary>授權列：登入那一位的每一列授權</summary>
    public List<vw_asset_registry> List() =>
        store.QueryGrantItems();

    /// <summary>元素授權：data-asset 的功能他有沒有授權</summary>
    public bool Hidden(string? code) =>
        store.QueryGrantItems().Any(row => row.type == "asset" && row.code == code && row.granted == false);

    /// <summary>不能按的按鈕：登入那一位在一個畫面不能按的按鈕代號</summary>
    public List<string> Denied(string? controller, string? action) =>
        store.QueryDeniedItems(controller, action);

    /// <summary>按鈕授權：送來的動作裡有沒有他不能按的按鈕</summary>
    public bool Refused(string? controller, string? action, IEnumerable<string> keys) =>
        store.QueryRefused(controller, action, [.. keys]);

    /// <summary>功能選單：外框左邊列的那幾項</summary>
    public List<vw_asset_registry> Menu() =>
        [.. store.QueryGrantItems().Where(row => row.type == "asset" && row.in_menu == true)];

    /// <summary>進網址：登入那一位能不能進這個網址</summary>
    public bool Entry(string? controller, string? action) =>
        store.QueryEntry(controller, action);
}

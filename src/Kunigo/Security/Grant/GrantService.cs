using Models.Shared;

namespace Kunigo.Security.Grant;

/// <summary>授權查詢：網址過濾器、畫面元素、外框、首頁共用；問的都是登入的那一位（連線設定 app.account_id）</summary>
public class GrantService(GrantLogic logic)
{
    #region 授權

    /// <summary>授權列：登入那一位的每一列授權和他的首頁</summary>
    public List<vw_asset_registry> LoadGrantList() =>
        logic.List();

    /// <summary>畫面元素無授權：data-asset 代碼</summary>
    public bool LoadHidden(string? code) =>
        logic.Hidden(code);

    /// <summary>登入的那一位在一個畫面不能按的按鈕：代號；沒有是零筆</summary>
    public List<string> LoadDeniedList(string? controller, string? action) =>
        logic.Denied(controller, action);

    /// <summary>按鈕授權：送來的動作裡有沒有他不能按的按鈕</summary>
    public bool LoadRefused(string? controller, string? action, IEnumerable<string> keys) =>
        logic.Refused(controller, action, keys);

    /// <summary>外框的目錄：列在功能選單的那幾項</summary>
    public List<vw_asset_registry> LoadMenu() =>
        logic.Menu();

    /// <summary>進網址：登入那一位能不能進這個網址</summary>
    public bool LoadEntry(string? controller, string? action) =>
        logic.Entry(controller, action);

    #endregion
}

using Models.Access;

namespace Kunigo.Security.Grant;

/// <summary>授權：照 vw_grant 算好的欄挑出畫面元素、功能選單、首頁（能不能進網址由資料庫的 can_enter 答）</summary>
public static class GrantLogic
{
    /// <summary>畫面元素無授權：data-asset 代碼</summary>
    /// <param name="rows">授權列</param>
    /// <param name="code">資產代碼</param>
    public static bool Hidden(IReadOnlyList<vw_grant> rows, string? code) =>
        rows.Any(row => row.type == "asset" && row.code == code && row.granted == false);

    /// <summary>這個網址是哪一個畫面：目錄登記了就是它，沒登記（那一頁送出的動作、部分視圖）是同一支控制器的 Index</summary>
    /// <param name="rows">授權列</param>
    /// <param name="controller">控制器</param>
    /// <param name="action">動作</param>
    public static string Page(IReadOnlyList<vw_grant> rows, string? controller, string? action) =>
        rows.Where(row => row.type == "asset" && row.asset_type == "page" && row.url == $"{controller}/{action}").Select(row => row.url!).DefaultIfEmpty($"{controller}/Index").First();

    /// <summary>一個畫面不能按的按鈕：代號</summary>
    /// <param name="rows">授權列</param>
    /// <param name="page">畫面的網址</param>
    public static List<string> Denied(IReadOnlyList<vw_grant> rows, string page) =>
        [.. rows.Where(row => row.type == "asset" && row.asset_type == "component" && row.granted == false && row.url!.StartsWith(page + ".", StringComparison.Ordinal)).Select(row => row.url![(page.Length + 1)..])];

    /// <summary>送來的動作是哪一顆按鈕：復原是它要復原的那一顆，客戶的網址有停用、重新產生兩個動作，其他就是動作的名字</summary>
    /// <param name="page">畫面的網址</param>
    /// <param name="action">送來的動作</param>
    public static string Button(string page, string action) => (page, action) switch
    {
        ("Block/Index", "restore") => "lift",
        ("Pm/Index", "stop" or "renew") => "link",
        ("Pm/Index", "restore") => "back",
        (_, "restore") => "delete",
        _ => action,
    };

    /// <summary>外框的目錄：列在功能選單的那幾項（資料庫算好的 in_menu，照 vw_grant 的順序）</summary>
    /// <param name="rows">授權列</param>
    public static List<vw_grant> Navigation(IReadOnlyList<vw_grant> rows) =>
        [.. rows.Where(row => row.type == "asset" && row.in_menu == true)];

    /// <summary>首頁：資料庫算好的那一頁（is_home）；沒有是零筆</summary>
    /// <param name="rows">授權列</param>
    public static List<vw_grant> Home(IReadOnlyList<vw_grant> rows) =>
        [.. rows.Where(row => row.type == "asset" && row.is_home == true)];
}

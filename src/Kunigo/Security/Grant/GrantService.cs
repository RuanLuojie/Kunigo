using System.Collections.Concurrent;
using Models.Access;

namespace Kunigo.Security.Grant;

/// <summary>授權查詢：網址過濾器、畫面元素、側欄、首頁共用</summary>
/// <remarks>一個請求一個實體（Scoped）：同一請求只查一次 vw_grant。</remarks>
public class GrantService(GrantStore store)
{
    /// <summary>本次請求查過的授權列</summary>
    private readonly ConcurrentDictionary<int, List<vw_grant>> held = new();

    #region 授權

    /// <summary>單一帳號的授權列</summary>
    /// <param name="accountId">帳號編號；未登入為 0</param>
    public List<vw_grant> LoadGrantList(int accountId) =>
        held.GetOrAdd(accountId, store.QueryGrantList);

    /// <summary>這個人在一個畫面不能按的按鈕：代號；沒有是零筆</summary>
    /// <param name="accountId">帳號編號；未登入為 0</param>
    /// <param name="controller">控制器</param>
    /// <param name="action">動作</param>
    public List<string> LoadDeniedList(int accountId, string? controller, string? action)
    {
        var rows = LoadGrantList(accountId);

        return GrantLogic.Denied(rows, GrantLogic.Page(rows, controller, action));
    }

    /// <summary>這個人能不能進這個網址</summary>
    /// <param name="accountId">帳號編號；未登入為 0</param>
    /// <param name="controller">控制器；不是控制器的動作是空的</param>
    /// <param name="action">動作</param>
    public bool LoadEntry(int accountId, string? controller, string? action) =>
        store.QueryEntry(accountId, controller, action);

    #endregion
}

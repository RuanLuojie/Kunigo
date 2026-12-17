using Models.Access;
using Models.Event;

namespace Kunigo.Areas.Saas.Store;

/// <summary>監控台唯一碰資料庫的型別：讀 event 庫的 vw_watch，和 access 庫的 vw_grant（能處理的那幾頁叫什麼、在哪裡）</summary>
/// <remarks>每一列的 type 是畫面上的一種東西；條件寫上 type，資料庫只算要的那一種。</remarks>
public class WatchStore(EventDbContext events, AccessDbContext access)
{
    #region 專用查詢方法

    /// <summary>單一：要注意的那一筆的現況、走勢、最近的事件；不在這一段時間裡是空的</summary>
    /// <param name="range">看多久</param>
    /// <param name="id">那一筆的編號</param>
    public vw_watch? QueryWatchItem(string range, string id) =>
        events.vw_watches.FirstOrDefault(row => row.type == "detail" && row.range == range && row.id == id);

    /// <summary>列表：畫面上的一種東西，照畫面上的順序</summary>
    /// <param name="type">range、part、tile、event、place 其中一種</param>
    /// <param name="range">看多久；range、place 這兩種不分看多久，給空的</param>
    /// <param name="part">哪一種功能；不分功能的給空的</param>
    /// <param name="skip">跳過前面幾筆</param>
    /// <param name="take">要幾筆</param>
    public List<vw_watch> QueryWatchItems(string type, string? range = null, string? part = null, int skip = 0, int take = 100) =>
        [.. events.vw_watches
            .Where(row => row.type == type && (range == null || row.range == range) && (part == null || row.part == part))
            .OrderBy(row => row.position)
            .Skip(skip)
            .Take(take)];

    /// <summary>列表：他進得去的頁裡，代碼是這幾個的，照功能選單的順序</summary>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="codes">頁在目錄上的代碼</param>
    public List<vw_grant> QueryGrantItems(int accountId, IReadOnlyList<string> codes) =>
        [.. access.vw_grants
            .Where(row => row.account_id == accountId && row.type == "asset" && row.granted == true && codes.Contains(row.code!))
            .OrderBy(row => row.seat)];

    #endregion
}

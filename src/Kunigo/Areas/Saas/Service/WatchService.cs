using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>監控台：把入口收到的值換成 Logic 要的形狀交給 Logic，結果原樣交回</summary>
public class WatchService(WatchLogic logic)
{
    /// <summary>監控台的內容</summary>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="range">看多久</param>
    /// <param name="part">看哪一種功能</param>
    /// <param name="item">看哪一筆要注意的，它的編號</param>
    /// <param name="page">要注意的第幾頁</param>
    public WatchLogic.Board LoadBoard(int accountId, string? range, string? part, string? item, int page) =>
        logic.Open(accountId, range, part, item, page);
}

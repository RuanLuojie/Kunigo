using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>監控台：把入口收到的值換成 Logic 要的形狀交給 Logic，結果原樣交回</summary>
public class WatchService(WatchLogic logic)
{
    /// <summary>現在的功能：選的時間範圍和功能</summary>
    public vw_watch LoadPart(string? range, string? part) =>
        logic.OpenPart(range, part);

    /// <summary>監控台內容：現在的功能和那一筆要看的</summary>
    public List<vw_watch> LoadBoard(vw_watch now, string? id) =>
        logic.OpenBoard(now, id);

    /// <summary>注意事項：現在的功能的那一頁</summary>
    public PageQuery.Found<vw_watch> LoadEvents(vw_watch now, int page) =>
        logic.OpenEvents(now, page);
}

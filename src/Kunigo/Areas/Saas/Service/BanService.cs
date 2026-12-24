using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>黑名單：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class BanService(BanLogic logic)
{
    /// <summary>黑名單一頁：查詢區條件和排序對得上的那一頁</summary>
    public PageQuery.Found<vw_block_list> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>黑名單紀錄：這一頁的一頁紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>儲存：新增、改到期時間，或一次改很多筆</summary>
    public PageData.Answer LoadSaved(IReadOnlyList<vw_block_list> rows, string actorNo) =>
        logic.Save(rows, actorNo);

    /// <summary>解除：放行一筆被擋的</summary>
    public PageData.Answer LoadLifted(int id, string actorNo) =>
        logic.Lift(id, actorNo);

    /// <summary>復原解除：收回剛才的解除</summary>
    public PageData.Answer LoadRestored(int id, string actorNo) =>
        logic.Restore(id, actorNo);
}

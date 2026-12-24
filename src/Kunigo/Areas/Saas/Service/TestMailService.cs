using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>註冊用信箱：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class TestMailService(TestMailLogic logic)
{
    /// <summary>使用人：可以選的每一個人</summary>
    public List<vw_address> LoadPeople() =>
        logic.People();

    /// <summary>網域：可以選的 Cloudflare 上的網域</summary>
    public Task<List<string>> LoadZones(CancellationToken cancellationToken) =>
        logic.Zones(cancellationToken);

    /// <summary>信箱一頁：查詢區條件和排序對得上的那一頁</summary>
    public PageQuery.Found<vw_address> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>信箱紀錄：這一頁的一頁紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    public PageData.Answer LoadSaved(IReadOnlyList<vw_address> rows, string actorNo) =>
        logic.Save(rows, actorNo);

    /// <summary>刪除：收回一個收信位址</summary>
    public PageData.Answer LoadDeleted(Guid id, string actorNo) =>
        logic.Delete(id, actorNo);

    /// <summary>復原刪除：收回剛才的刪除</summary>
    public PageData.Answer LoadRestored(Guid id) =>
        logic.Restore(id);
}

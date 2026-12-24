using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>客戶：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class CustomerService(CustomerLogic logic)
{
    /// <summary>客戶一頁：查詢區條件和排序對得上的那一頁</summary>
    public PageQuery.Found<vw_pm> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>客戶的來源：下拉選單要列的每一種</summary>
    public List<vw_customer> LoadSources() =>
        logic.Sources();

    /// <summary>客戶紀錄：這一頁的一頁紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>儲存：註冊、修改，或一次改很多筆</summary>
    public PageData.Answer LoadSaved(IReadOnlyList<vw_pm> rows) =>
        logic.Save(rows);

    /// <summary>儲存並開案件：註冊一個客戶，一次開一張洽詢</summary>
    public PageData.Answer LoadWelcomed(IReadOnlyList<vw_pm> rows, string actorNo) =>
        logic.SaveOpen(rows, actorNo);

    /// <summary>開新案件：替客戶開一張洽詢</summary>
    public PageData.Answer LoadOpened(int id, string actorNo) =>
        logic.Open(id, actorNo);

    /// <summary>刪除：刪掉一個客戶</summary>
    public PageData.Answer LoadDeleted(int id, string actorNo) =>
        logic.Delete(id, actorNo);

    /// <summary>復原刪除：收回剛才的刪除</summary>
    public PageData.Answer LoadRestored(int id) =>
        logic.Restore(id);
}

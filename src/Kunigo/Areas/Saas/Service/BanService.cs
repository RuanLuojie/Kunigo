using Models.Event;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Security.Audit;

namespace Kunigo.Areas.Saas.Service;

/// <summary>黑名單：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class BanService(BanLogic logic)
{
    /// <summary>一頁資料</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_block_list> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet LoadLog(PageData.LogFind find) =>
        logic.Log(find);

    /// <summary>儲存：新增、改到期時間，或一次改很多筆</summary>
    /// <param name="input">要寫的每一筆</param>
    /// <param name="visit">這次請求送來的每一項</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="accountId">誰做的：帳號編號</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSaved(BanLogic.SaveInput input, AuditLogic.Visit visit, string actorNo, int accountId, CancellationToken cancellationToken) =>
        logic.Save(input, visit, actorNo, accountId, cancellationToken);

    /// <summary>對一筆做一件事：解除、復原</summary>
    /// <param name="input">哪一筆、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadActed(PageData.ActInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Act(input, actorNo, cancellationToken);
}

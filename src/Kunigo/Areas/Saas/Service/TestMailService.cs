using Models.Edge;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>註冊用信箱：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class TestMailService(TestMailLogic logic)
{
    /// <summary>下拉選單要列的使用人、網域</summary>
    /// <param name="cancellationToken">請求取消</param>
    public Task<TestMailLogic.Options> LoadOptions(CancellationToken cancellationToken) =>
        logic.Open(cancellationToken);

    /// <summary>一頁資料</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_mailbox> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet LoadLog(PageData.LogFind find) =>
        logic.Log(find);

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    /// <param name="input">要寫的每一筆</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSaved(TestMailLogic.SaveInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Save(input, actorNo, cancellationToken);

    /// <summary>對一筆做一件事：刪除、復原</summary>
    /// <param name="input">哪一筆、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadActed(PageData.ActInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Act(input, actorNo, cancellationToken);
}

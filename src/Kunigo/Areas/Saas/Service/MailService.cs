using Models.Mail;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>信件：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class MailService(MailLogic logic)
{
    /// <summary>一頁資料</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_mail> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>一封信的內容</summary>
    /// <param name="id">哪一封</param>
    public string LoadBody(string id) =>
        logic.Body(id);

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一封、操作的人、主旨、從第幾筆拿幾筆</param>
    public PageData.LogSheet LoadLog(PageData.LogFind find) =>
        logic.Log(find);

    /// <summary>對一封信做一件事：重寄</summary>
    /// <param name="input">哪一封、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadActed(PageData.ActInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Act(input, actorNo, cancellationToken);
}

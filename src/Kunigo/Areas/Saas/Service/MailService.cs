using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>信件：把信件頁送來的值交給 Logic，結果交回給 IT</summary>
public class MailService(MailLogic logic)
{
    /// <summary>信件列表：給 IT 一頁信</summary>
    public PageQuery.Found<vw_mail> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>信的內容：給 IT 一封信寄出去的樣子</summary>
    public string LoadBody(Guid id) =>
        logic.Body(id);

    /// <summary>信件紀錄：給 IT 一頁重寄的紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>重寄：把 IT 按的重寄交給 Logic</summary>
    public PageData.Answer LoadRetried(Guid id) =>
        logic.Retry(id);
}

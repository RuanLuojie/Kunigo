using System.Linq.Expressions;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>信件：讓 IT 看 Kunigo 排進來的每一封信寄得怎樣，寄不出去的修好後重寄</summary>
public class MailLogic(MailStore store, ChangeStore changes)
{
    /// <summary>紀錄的頁代號：讓信件頁的紀錄記在 vw_event_log 的 mail 這一頁</summary>
    private const string PageKey = "mail";

    /// <summary>畫面用到的欄：信件一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_mail, vw_mail>> Shown = row => new vw_mail
    {
        id = row.id,
        subject = row.subject,
        recipient_text = row.recipient_text,
        state = row.state,
        state_text = row.state_text,
        steps_text = row.steps_text,
        created_text = row.created_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 信件

    /// <summary>信件列表：給 IT 照查詢條件和排序的一頁信，沒指定排序時新的在上面</summary>
    public PageQuery.Found<vw_mail> List(PageData.Find find) =>
        store.QueryMailItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_mail.type), value = "mail" }), Shown);

    /// <summary>信的內容：給 IT 資料庫畫好的這封信，密碼、加入碼遮著</summary>
    public string Body(Guid id) =>
        string.Concat(store.QueryMailItem([new PageQuery.Term { field = nameof(vw_mail.type), value = "mail" }, new PageQuery.Term { field = nameof(vw_mail.id), value = id.ToString() }])?.screen_html);

    /// <summary>信件紀錄：給 IT 誰在什麼時候重寄的紀錄，新的在上面</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>重寄：讓被拒、不確定的信由 Kunigo.MailJob 再寄一次</summary>
    public PageData.Answer Retry(Guid id)
    {
        store.InsertMailList([new mail { type = "retry", mail_id = id }]);

        var subject = string.Concat(store.QueryMailItem([new PageQuery.Term { field = nameof(vw_mail.type), value = "mail" }, new PageQuery.Term { field = nameof(vw_mail.id), value = id.ToString() }])?.subject);

        return PageData.Answer.Success("已重寄 " + subject, id.ToString(), subject);
    }

    #endregion
}

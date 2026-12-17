using Models.Mail;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>信件：IT 看 Kunigo 排進來的每一封信寄得怎樣，寄不出去的修好之後按一下就重寄</summary>
/// <remarks>這一頁照公版，只看不改：查一頁、重寄、紀錄。只列 Kunigo 排進來的信（vw_mail 的 type 是 mail），人員在 WebMail 寄的、收到的信不在這裡。
/// 信由 Kunigo.MailJob 寄；這裡只寫「管理員要重寄」，
/// 清單上的狀態、寄的過程是資料庫從每一次寄的紀錄算的。信的內容是資料庫畫好的那一份：收信的人看到的樣子，密碼、加入碼遮著。</remarks>
public class MailLogic(MailStore store, ChangeStore changes, AuditStore audit)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "mail";

    /// <summary>這一頁列的那一種信在 vw_mail 的 type：Kunigo 排進來的</summary>
    private const string Kind = "mail";

    #region 信件

    /// <summary>查一頁資料：照查詢區填的條件、表頭點的排序，只拿畫面上那一頁；沒指定排序時新的在上面</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_mail> List(PageData.Find find)
    {
        // 條件：Kunigo 排進來的信，加上查詢區填的
        var found = store.QueryMailItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_mail.type), value = Kind }, .. PageData.Terms(find)],
            sort = find.sort ?? nameof(vw_mail.created_at),
            desc = find.sort == null || find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        });

        return new PageData.Sheet<vw_mail> { rows = found.rows, total = found.total, start = found.skip, seen = found.seen };
    }

    /// <summary>一封信的內容：資料庫畫好的那一份（密碼、加入碼遮著）；找不到、不是 Kunigo 排進來的是空的</summary>
    /// <param name="id">哪一封</param>
    public string Body(string id) =>
        string.Concat(new[] { store.QueryMailItem(Guid.TryParse(id, out var key) ? key : Guid.Empty) }
            .OfType<vw_mail>().Where(one => one.type == Kind).Select(one => one.screen_html));

    /// <summary>查紀錄：信件的紀錄（誰在什麼時候重寄），新的在上面，只拿一頁</summary>
    /// <param name="find">哪一封、操作的人、主旨、從第幾筆拿幾筆</param>
    public PageData.LogSheet Log(PageData.LogFind find) =>
        PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, find)));

    /// <summary>對一封信做一件事：重寄（被拒、不確定的才行）</summary>
    /// <param name="input">哪一封、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(PageData.ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 那一封信現在的樣子；不是 Kunigo 排進來的當成沒有
        var id = Guid.TryParse(input.id, out var key) ? key : Guid.Empty;
        var row = new[] { store.QueryMailItem(id) }.OfType<vw_mail>().FirstOrDefault(one => one.type == Kind);

        // 做不成的原因
        var reasons = new[]
        {
            (when: input.action != "retry", text: "沒有這個動作"),
            (when: row == null, text: "找不到這封信，重新整理後再看"),
            (when: row != null && row.state is not ("rejected" or "uncertain"), text: "只有被拒、不確定的信可以重寄"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫一列「管理員要重寄」：這封信回到排著，Kunigo.MailJob 照寄件服務的順序重新試
        store.InsertMailList([new mail { type = "retry", mail_id = id }]);

        // 記一筆紀錄
        var subject = string.Concat(row!.subject);
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, id.ToString(), subject, "retry", [])], cancellationToken);

        return PageData.Answer.Success("已重寄 " + subject, id.ToString(), subject);
    }

    #endregion
}

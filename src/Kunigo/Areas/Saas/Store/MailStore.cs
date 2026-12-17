using Microsoft.EntityFrameworkCore;
using System.Linq.Expressions;
using Models.Mail;

namespace Kunigo.Areas.Saas.Store;

/// <summary>信件、WebMail 唯一碰資料庫的型別：讀 mail 庫的 vw_mail，寫 mail</summary>
/// <remarks>只讀畫面要的欄位：交給寄件服務的 html、範本變數（裡面有解開的密碼、加入碼）、圖不讀進站台；信件頁看的內容是 screen_html（密碼、加入碼遮著）。
/// 信由 Kunigo.MailJob 寄；這裡寫「管理員要重寄」、人員在 WebMail 寫的信，和他對信做的事（看過、搬動、旗標、分類、草稿、附件、資料夾、簽名、規則）。每一封信現在走到哪裡、在哪一個信件匣由資料庫算；規則由資料庫在收信時照做。
/// 誰看得到哪幾列由資料庫的 Row-Level Security 照登入的人決定。</remarks>
public class MailStore(MailDbContext letters)
{
    /// <summary>列表讀的欄位：編號、種類、狀態、主旨、時刻，畫面上寫的字（對方、收件人、狀態、時間、寄的過程、內文的開頭、在哪一個信件匣、規則的條件和動作），在哪一個信件匣、旗標、分類、附件幾個多大，信件匣排第幾個、右邊的數字、第幾層、上一層、底下有幾個，往來過的信箱；內文、檔的內容不讀</summary>
    private static readonly Expression<Func<vw_mail, vw_mail>> Shown = row => new vw_mail
    {
        box_text = row.box_text,
        rule_text = row.rule_text,
        action_text = row.action_text,
        answer_text = row.answer_text,
        source_id = row.source_id,
        depth = row.depth,
        trail = row.trail,
        child_count = row.child_count,
        id = row.id,
        type = row.type,
        state = row.state,
        subject = row.subject,
        created_at = row.created_at,
        recipient_text = row.recipient_text,
        state_text = row.state_text,
        created_text = row.created_text,
        steps_text = row.steps_text,
        who_text = row.who_text,
        part_text = row.part_text,
        brief_text = row.brief_text,
        preview_text = row.preview_text,
        mark_text = row.mark_text,
        box = row.box,
        flag = row.flag,
        tag = row.tag,
        file_id = row.file_id,
        file_count = row.file_count,
        file_size = row.file_size,
        size_text = row.size_text,
        position = row.position,
        count_text = row.count_text,
    };

    /// <summary>單一讀的欄位：列表的那幾欄，加上寄件人、副本、密件副本、內文（純文字），回覆、全部回覆、轉寄時的收件人、副本、主旨和接在內文下面的原信（html），草稿的副本、密件副本，草稿回的是哪一封，檔的內容和種類，畫面上看的內文（信、草稿、簽名的 html），寄件人的信箱，規則的條件和動作（headers）</summary>
    private static readonly Expression<Func<vw_mail, vw_mail>> Whole = row => new vw_mail
    {
        id = row.id,
        type = row.type,
        state = row.state,
        subject = row.subject,
        created_at = row.created_at,
        recipient_text = row.recipient_text,
        state_text = row.state_text,
        created_text = row.created_text,
        steps_text = row.steps_text,
        who_text = row.who_text,
        from = row.from,
        text = row.text,
        answer_text = row.answer_text,
        again_text = row.again_text,
        quote_html = row.quote_html,
        all_text = row.all_text,
        forward_text = row.forward_text,
        cc_text = row.cc_text,
        bcc_text = row.bcc_text,
        answer_cc_text = row.answer_cc_text,
        answer_bcc_text = row.answer_bcc_text,
        source_id = row.source_id,
        box = row.box,
        flag = row.flag,
        tag = row.tag,
        file_id = row.file_id,
        file_count = row.file_count,
        file_size = row.file_size,
        content = row.content,
        content_type = row.content_type,
        screen_html = row.screen_html,
        address_text = row.address_text,
        headers = row.headers,
    };

    #region 專用查詢方法

    /// <summary>單一：編號指到的那一封信；沒有是空的</summary>
    /// <param name="id">那一封信的編號</param>
    public vw_mail? QueryMailItem(Guid id) =>
        letters.vw_mails.Where(row => row.id == id).Select(Whole).FirstOrDefault();

    /// <summary>列表：vw_mail 裡對得上每一個條件的信，照指定的欄排好，只拿其中一頁</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一封所在的那一頁</param>
    public PageQuery.Found<vw_mail> QueryMailItems(PageQuery.Search search) =>
        PageQuery.Find(letters.vw_mails, search, Shown);

    /// <summary>計數：收件匣和自己開的資料夾裡，現在符合這些規則條件的信有幾封（資料庫的 mail.rule_count 照 vw_mail 數）</summary>
    /// <param name="terms">規則的條件，JSON：{"sender": …, "attachment": true, …}</param>
    public int QueryRuleCount(string terms) =>
        letters.Database.SqlQuery<int>($"SELECT mail.rule_count({terms}::jsonb) AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>mail 的寫入：編號是空的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertMailList(IReadOnlyList<mail> rows)
    {
        var ids = rows.Where(row => row.id != Guid.Empty).Select(row => row.id).ToList();
        var held = letters.mail.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            letters.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            letters.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是空的是新的
        letters.mail.AddRange(rows.Where(row => row.id == Guid.Empty));

        letters.SaveChanges();
    }

    /// <summary>mail 的刪除：把這幾列刪掉（草稿、附件、自己開的資料夾、規則）</summary>
    /// <param name="ids">要刪的每一列的編號</param>
    public void DeleteMailList(IReadOnlyList<Guid> ids) =>
        letters.mail.Where(row => ids.Contains(row.id)).ExecuteDelete();

    /// <summary>規則的套用：對現在符合這一條規則的信做它的動作（資料庫的 mail.apply_rule），回做了幾封</summary>
    /// <param name="id">那一條規則的編號</param>
    public int InsertRuleApply(Guid id) =>
        letters.Database.SqlQuery<int>($"SELECT mail.apply_rule({id}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

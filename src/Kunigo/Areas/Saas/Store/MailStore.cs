using Microsoft.EntityFrameworkCore;
using System.Linq.Expressions;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>信件資料：信件頁和 WebMail 讀 vw_mail、寫 mail、叫 mail 的函式都經過這裡</summary>
public class MailStore(SharedDbContext letters)
{
    /// <summary>列表的欄位：讓列表不讀看的內文、原信、檔的內容</summary>
    private static readonly Expression<Func<vw_mail, vw_mail>> Brief = row => new vw_mail
    {
        type = row.type,
        id = row.id,
        mail_id = row.mail_id,
        kind = row.kind,
        state = row.state,
        state_text = row.state_text,
        subject = row.subject,
        recipient_text = row.recipient_text,
        who_text = row.who_text,
        address_text = row.address_text,
        created_at = row.created_at,
        created_text = row.created_text,
        part_text = row.part_text,
        brief_text = row.brief_text,
        preview_text = row.preview_text,
        mark_text = row.mark_text,
        about_text = row.about_text,
        spoken_text = row.spoken_text,
        steps_text = row.steps_text,
        html = row.html,
        source_id = row.source_id,
        box = row.box,
        box_text = row.box_text,
        flag = row.flag,
        tag = row.tag,
        tag_codes = row.tag_codes,
        tag_names = row.tag_names,
        attached = row.attached,
        file_id = row.file_id,
        file_count = row.file_count,
        file_size = row.file_size,
        size_text = row.size_text,
        content_type = row.content_type,
        editable = row.editable,
        position = row.position,
        count_text = row.count_text,
        depth = row.depth,
        trail = row.trail,
        child_count = row.child_count,
        is_fixed = row.is_fixed,
        icon = row.icon,
        blank_text = row.blank_text,
        read_all = row.read_all,
        movable = row.movable,
        rule_text = row.rule_text,
        action_text = row.action_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 專用查詢方法

    /// <summary>單一列：每一個條件都對得上的那一列，連同看的內文、原信、檔的內容；沒有是空的</summary>
    public vw_mail? QueryMailItem(IReadOnlyList<PageQuery.Term> terms) =>
        PageQuery.First(letters.vw_mails, terms);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一頁；一共幾筆由資料庫數</summary>
    public PageQuery.Found<vw_mail> QueryMailItems(PageQuery.Search search, Expression<Func<vw_mail, vw_mail>>? shape = null) =>
        PageQuery.Find(letters.vw_mails, search, shape ?? Brief);

    /// <summary>信件匣現在算哪一個：給 WebMail 照代號查現在要看哪一個，刪掉的資料夾是刪除的郵件（mail.box_now）</summary>
    public string QueryBoxNow(string code) =>
        letters.Database.SqlQuery<string>($"SELECT mail.box_now({code}) AS \"Value\"").AsEnumerable().First();

    /// <summary>沒有信時的字：給 WebMail 的清單一封也沒有時寫的那一句（mail.blank_text）</summary>
    public string QueryBlankText(string? box, string? find, string? only, string? scope) =>
        letters.Database.SqlQuery<string>($"SELECT mail.blank_text({box}::text, {find}::text, {only}::text, {scope}::text) AS \"Value\"").AsEnumerable().First();

    /// <summary>規則符合幾封：給規則表單算收件匣和自己開的資料夾裡現在符合條件的信（mail.rule_count）</summary>
    public int QueryRuleCount(string? terms) =>
        letters.Database.SqlQuery<int>($"SELECT mail.rule_count({terms}::jsonb) AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫入信：新增或整列換成送來的值，created_at 不換</summary>
    public void InsertMailList(IReadOnlyList<mail> rows)
    {
        letters.mail.UpdateRange(rows);
        letters.SaveChanges();
    }

    /// <summary>刪除信：把這幾列從 mail 刪掉</summary>
    public void DeleteMailList(IReadOnlyList<Guid> ids)
    {
        ids.ToList().ForEach(id => letters.Entry(new mail { id = id }).State = EntityState.Deleted);
        letters.SaveChanges();
    }

    /// <summary>看過了：把打開的那一封，或一個信件匣裡每一封還沒看過的信記成看過了（mail.read_letters），回記了幾封</summary>
    public int InsertReadList(Guid? letter, string? box) =>
        letters.Database.SqlQuery<int>($"SELECT mail.read_letters({letter}::uuid, {box}::text) AS \"Value\"").AsEnumerable().First();

    /// <summary>刪除勾的信：ids 搬到刪除的郵件，gone 永久刪除（mail.remove_letters）</summary>
    public void DeleteLetterList(IReadOnlyList<Guid> ids, IReadOnlyList<Guid> gone) =>
        letters.Database.ExecuteSql($"SELECT mail.remove_letters({ids.ToArray()}, {gone.ToArray()})");

    /// <summary>套用規則：對現在符合這一條規則的信做它的動作（mail.apply_rule），回做了幾封</summary>
    public int InsertRuleApply(Guid id) =>
        letters.Database.SqlQuery<int>($"SELECT mail.apply_rule({id}) AS \"Value\"").AsEnumerable().First();

    #endregion
}

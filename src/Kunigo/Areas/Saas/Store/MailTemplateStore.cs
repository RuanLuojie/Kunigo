using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>信件範本唯一碰資料庫的型別：讀 vw_message_template，寫 message_template</summary>
public class MailTemplateStore(SharedDbContext letters)
{
    #region 專用查詢方法

    /// <summary>單一：每一個條件都對得上的那一列；沒有是空的</summary>
    public vw_message_template? QueryTemplateItem(IReadOnlyList<PageQuery.Term> terms) =>
        PageQuery.First(letters.vw_message_templates, terms);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好</summary>
    public PageQuery.Found<vw_message_template> QueryTemplateItems(PageQuery.Search search, Expression<Func<vw_message_template, vw_message_template>>? shape = null) =>
        PageQuery.Find(letters.vw_message_templates, search, shape);

    /// <summary>信的畫面：資料庫把內容和樣子組成範本頁上的那一封（message_template.screen）</summary>
    public string? QueryScreen(message_template letter) =>
        letters.Database.SqlQuery<string?>($"SELECT message_template.screen({letter.code}, {letter.preview}, {letter.heading}, {letter.blocks}::jsonb, {letter.style}::jsonb) AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>message_template 的寫入：每一列都是新的一版，一次全部寫好，有一列寫不進去就一列都不寫</summary>
    public void InsertTemplateList(IReadOnlyList<message_template> rows)
    {
        letters.message_templates.AddRange(rows);
        letters.SaveChanges();
    }

    #endregion
}

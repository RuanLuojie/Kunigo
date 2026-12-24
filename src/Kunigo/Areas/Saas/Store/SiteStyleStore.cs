using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>站台樣式唯一碰資料庫的型別：讀 vw_site_style，寫 site_style</summary>
public class SiteStyleStore(SharedDbContext shared)
{
    #region 專用查詢方法

    /// <summary>單一：每一個條件都對得上的那一列；沒有是空的</summary>
    public vw_site_style? QueryStyleItem(IReadOnlyList<PageQuery.Term> terms) =>
        PageQuery.First(shared.vw_site_styles, terms);

    /// <summary>還沒儲存的樣子：資料庫把畫面上現在的值算成用在畫面上的樣子（site_style.look）</summary>
    public vw_site_style? QueryLook(site_style row) =>
        shared.vw_site_styles.FromSql($"""
            SELECT 0 AS id, 'preview' AS type, NULL AS code, {row.title} AS title, {row.description} AS description, {row.is_listed} AS is_listed, {row.accent} AS accent,
                   {row.logo} AS logo, {row.client_logo} AS client_logo, {row.share} AS share, {row.wall} AS wall, {row.wall_color} AS wall_color,
                   l.*, NULL AS company, NULL::bytea AS content, NULL AS content_type
              FROM site_style.look({row.logo}, {row.client_logo}, {row.share}, {row.wall}, {row.accent}) AS l
            """).AsEnumerable().FirstOrDefault();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>site_style 的寫入：每一列都是新的一列，一次全部寫好，有一列寫不進去就一列都不寫</summary>
    public void InsertStyleList(IReadOnlyList<site_style> rows)
    {
        shared.site_styles.AddRange(rows);
        shared.SaveChanges();
    }

    #endregion
}

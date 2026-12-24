using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>使用說明：唯一碰資料庫 help 的型別</summary>
public class HelpStore(SharedDbContext shared)
{
    #region 專用查詢方法

    /// <summary>列表：文件目錄和一篇文章的內容；沒說哪一篇就是第一篇</summary>
    public List<vw_help> QueryHelpItems(string? code) =>
        [.. shared.vw_helps.Where(one => one.article_code == null || one.article_code == code || (code == null && one.is_first == true)).OrderBy(one => one.seat)];

    #endregion
}

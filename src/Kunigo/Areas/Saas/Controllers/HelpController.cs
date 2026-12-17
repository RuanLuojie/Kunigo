using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>使用說明：他能用的每一個功能怎麼操作，一篇文章一個網址</summary>
/// <remarks>從個人面板打開；不登記在功能目錄，登入了就進得來。每個人都有的文章一直在；要某個功能才看得到的，照他的授權列出。</remarks>
public class HelpController(GrantService grant, HelpBook book) : BaseController
{
    /// <summary>打開一篇文章；沒帶代碼是第一篇，沒有或看不到的代碼轉到第一篇</summary>
    /// <param name="id">文章代碼</param>
    [HttpGet]
    public IActionResult Index(string? id)
    {
        // 他看得到的文章：每個人都有的，和他有授權的功能的
        var rows = grant.LoadGrantList(AccountId);
        var visible = book.articles.Where(one => one.need == null || rows.Any(row => row.code == one.need && row.granted == true)).ToList();

        // 這一篇；找不到轉到第一篇
        return visible
            .Where(one => one.key == (id ?? visible[0].key))
            .Select(one => (IActionResult)View(new HelpPage(book, visible, one)))
            .DefaultIfEmpty(RedirectToAction(nameof(Index), new { id = (string?)null }))
            .First();
    }
}

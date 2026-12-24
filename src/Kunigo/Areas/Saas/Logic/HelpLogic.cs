using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>使用說明邏輯：讓人員看他可用功能怎麼操作</summary>
public class HelpLogic(HelpStore store)
{
    /// <summary>打開文章：讓人員看到文件目錄和他有權看的那一篇</summary>
    public List<vw_help> Help(string? id) =>
        store.QueryHelpItems(id);
}

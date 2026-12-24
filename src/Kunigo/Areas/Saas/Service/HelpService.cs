using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>使用說明傳遞：把控制器收到的代碼交給使用說明邏輯，結果交回</summary>
public class HelpService(HelpLogic logic)
{
    /// <summary>打開文章：讓人員看到文件目錄和那一篇</summary>
    public List<vw_help> LoadHelp(string? id) =>
        logic.Help(id);
}

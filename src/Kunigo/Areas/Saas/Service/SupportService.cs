using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>支援：把結果原樣交回</summary>
public class SupportService(SupportLogic logic)
{
    /// <summary>支援頁</summary>
    public SupportLogic.Page LoadPage() =>
        logic.Open();
}

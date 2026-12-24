using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>支援傳遞：把支援頁要的交回控制器</summary>
public class SupportService(SupportLogic logic)
{
    /// <summary>支援頁：讓人員看到有問題時找誰</summary>
    public vw_brand LoadPage() =>
        logic.Open();
}

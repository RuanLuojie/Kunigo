using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>站台樣式：把現在的樣式、圖交給畫面</summary>
public class SiteStyleService(SiteStyleLogic logic)
{
    /// <summary>現在的樣式：給畫面標題、標誌、主色、背景</summary>
    public vw_site_style LoadStyle() =>
        logic.Style();

    /// <summary>一張圖：給瀏覽器放上來的圖</summary>
    public vw_site_style? LoadImage(string code) =>
        logic.Image(code);

    /// <summary>加到手機桌面：給手機桌面用的名稱和圖示</summary>
    public Dictionary<string, object> LoadManifest() =>
        logic.Manifest();
}

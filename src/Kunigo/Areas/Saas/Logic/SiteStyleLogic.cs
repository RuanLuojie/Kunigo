using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>站台樣式：讓每一頁照架站的人選的標題、標誌、主色、背景畫</summary>
public class SiteStyleLogic(SiteStyleStore store)
{
    /// <summary>這一次請求用的樣式：一頁好幾個地方要用，只查一次</summary>
    private vw_site_style? style;

    /// <summary>現在的樣式：讓畫面拿到標題、標誌、主色、背景</summary>
    public vw_site_style Style() =>
        style ??= store.QueryStyleItem([new PageQuery.Term { field = nameof(vw_site_style.type), value = "style" }])!;

    /// <summary>一張圖：讓瀏覽器拿到放上來的標誌、圖示、背景</summary>
    public vw_site_style? Image(string code) =>
        store.QueryStyleItem([new PageQuery.Term { field = nameof(vw_site_style.type), value = "image" }, new PageQuery.Term { field = nameof(vw_site_style.code), value = code }]);

    /// <summary>加到手機桌面：讓手機知道桌面圖示下面寫什麼、用哪一張圖</summary>
    public Dictionary<string, object> Manifest()
    {
        var now = Style();

        return new Dictionary<string, object>
        {
            ["name"] = now.title!,
            ["short_name"] = now.title!,
            ["lang"] = "zh-Hant",
            ["start_url"] = "/",
            ["display"] = "browser",
            ["background_color"] = "#f6f6f4",
            ["theme_color"] = "#f6f6f4",
            ["icons"] = new[]
            {
                new Dictionary<string, string> { ["src"] = now.small_url!, ["sizes"] = "192x192", ["type"] = "image/png" },
                new Dictionary<string, string> { ["src"] = now.large_url!, ["sizes"] = "512x512", ["type"] = "image/png" },
            },
        };
    }
}

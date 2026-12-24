using Microsoft.AspNetCore.Http.Features;

namespace Kunigo.Extensions;

/// <summary>請求送來的原樣：路徑、「?」後面那段都不解開編碼；偵測規則看的是原樣</summary>
public static class RequestExtensions
{
    /// <summary>原樣路徑：不含「?」後面那段，不解開編碼</summary>
    public static string RawPath(this HttpContext context) =>
        RawTarget(context).Split('?', 2)[0];

    /// <summary>原樣查詢字串：「?」後面那段，不解開編碼；沒有是空的</summary>
    public static string? RawQuery(this HttpContext context) =>
        RawTarget(context).Split('?', 2).Skip(1).FirstOrDefault();

    /// <summary>請求目標：請求行上的路徑加「?」後面那段，原樣</summary>
    private static string RawTarget(HttpContext context) =>
        context.Features.Get<IHttpRequestFeature>()!.RawTarget;
}

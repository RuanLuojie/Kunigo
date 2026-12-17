using Microsoft.AspNetCore.Http.Features;

namespace Kunigo.Extensions;

/// <summary>請求送來的原樣：路徑、「?」後面那段都不解開編碼；偵測規則看的是原樣</summary>
public static class RequestExtensions
{
    /// <summary>路徑（原樣，不含「?」後面那段）</summary>
    /// <param name="context">本次請求</param>
    public static string RawPath(this HttpContext context) =>
        RawTarget(context).Split('?', 2)[0];

    /// <summary>「?」後面那段（原樣，不含「?」）；沒有是空的</summary>
    /// <param name="context">本次請求</param>
    public static string? RawQuery(this HttpContext context) =>
        RawTarget(context).Split('?', 2).Skip(1).FirstOrDefault();

    /// <summary>請求行上的目標（路徑加「?」後面那段，原樣）</summary>
    /// <param name="context">本次請求</param>
    private static string RawTarget(HttpContext context) =>
        context.Features.Get<IHttpRequestFeature>()!.RawTarget;
}

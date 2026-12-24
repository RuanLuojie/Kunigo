namespace Kunigo.Security.Page;

/// <summary>頁面的規矩：瀏覽器只載入自己站台的東西，被塞進頁面的程式跑不了</summary>
public static class PagePolicy
{
    public const string Text = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; frame-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'self'";

    /// <summary>這一頁多准一種：這一種東西也能從別的網站來（例：img-src 是圖片）</summary>
    public static void Opens(this HttpResponse response, string kind) =>
        response.Headers.ContentSecurityPolicy = response.Headers.ContentSecurityPolicy.ToString().Replace($"{kind} 'self'", $"{kind} 'self' http: https:");
}

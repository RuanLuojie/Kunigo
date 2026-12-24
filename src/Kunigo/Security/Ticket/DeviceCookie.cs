namespace Kunigo.Security.Ticket;

/// <summary>裝置憑證 Cookie：讓站台認得出是同一台瀏覽器，網路、裝置名稱一樣的另一台不算</summary>
public static class DeviceCookie
{
    /// <summary>Cookie 名稱：裝置憑證放在哪一個 Cookie</summary>
    public const string Name = "kunigo.device";

    /// <summary>Cookie 設定：網頁程式讀不到、不跨站帶，留到瀏覽器肯留的最久（400 天），每次登入重新算</summary>
    public static CookieOptions Options => new() { HttpOnly = true, SameSite = SameSiteMode.Strict, Path = "/", MaxAge = TimeSpan.FromDays(400) };

    /// <summary>裝置憑證：這台瀏覽器已經有的照用，沒有的發一個亂數</summary>
    public static string Keep(HttpContext context)
    {
        var secret = context.Request.Cookies[Name] is { Length: > 0 } held ? held : TicketCookie.NewSecret();
        context.Response.Cookies.Append(Name, secret, Options);

        return secret;
    }
}

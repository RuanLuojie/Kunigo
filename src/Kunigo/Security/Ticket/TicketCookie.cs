using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.WebUtilities;

namespace Kunigo.Security.Ticket;

/// <summary>票根 Cookie：讓站台在瀏覽器存登入的票根</summary>
public static class TicketCookie
{
    /// <summary>Cookie 名稱：票根放在哪一個 Cookie</summary>
    public const string Name = "kunigo.ticket";

    /// <summary>身分來源：認人那一層的名稱</summary>
    public const string Scheme = "Ticket";

    /// <summary>Cookie 設定：網頁程式讀不到、不跨站帶</summary>
    public static CookieOptions Options => new() { HttpOnly = true, SameSite = SameSiteMode.Strict, Path = "/" };

    /// <summary>新票根：每次登入發一個亂數</summary>
    public static string NewSecret() =>
        WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32));

    /// <summary>票根雜湊：讓資料庫用雜湊對到這台瀏覽器的票</summary>
    public static string Hash(string? secret) =>
        string.IsNullOrEmpty(secret) ? string.Empty : Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(secret))).ToLowerInvariant();
}

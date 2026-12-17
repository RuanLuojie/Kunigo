using System.ComponentModel.DataAnnotations;
using System.Net;
using System.Security.Cryptography;
using System.Text;

namespace Kunigo.Security.Ticket;

/// <summary>認人的邏輯：每一個請求拿票根加這一次的 IP，對到現在算數的那一張票，就是那一位</summary>
/// <remarks>查交給 TicketStore，自己不碰資料庫也不碰這一次請求；票算不算數（放行過、沒登出、沒有登出所有裝置、不早於密碼變更）由 vw_access 的 ticket 列算好。</remarks>
public class TicketLogic(TicketStore store)
{
    #region 規則

    /// <summary>票根放在哪一個 Cookie</summary>
    public const string CookieName = "kunigo.ticket";

    /// <summary>這個身分的來源</summary>
    public const string Scheme = "Ticket";

    #endregion

    #region 認人

    /// <summary>每一個請求認人：票根的雜湊與這一次的 IP 都對到的那一張算數的票；對不到是零筆</summary>
    /// <param name="secret">票根 Cookie 的值；沒有是空的</param>
    /// <param name="address">這一次請求的 IP（Address 寫成的字）</param>
    public List<Signed> Recognized(string? secret, string address) =>
        [.. store.QueryItem(Hash(secret), address)
            .Select(row => new Signed
            {
                account_id = row.account_id!.Value,
                employee_no = row.employee_no!,
                name = string.Concat(row.name),
                email = string.Concat(row.email),
                code = row.code!,
            })];

    #endregion

    #region 運算

    /// <summary>IP 寫成字：IPv4 寫成 IPv4，IPv6 照原樣寫完整的 IPv6；只有「IPv6 包著的 IPv4」（::ffff:1.2.3.4）還原成它包的那個 IPv4</summary>
    /// <remarks>不能一律轉成 IPv4：IPv6 轉成 IPv4 只留最後 32 位元，結尾一樣的不同 IPv6 會變成同一個 IP，偷票的人讓自己的 IPv6 結尾等於對方的 IPv4 就能冒用（滲透測試打出來的）。</remarks>
    /// <param name="address">連線的 IP（通道送來的 CF-Connecting-IP，或連線本身的 IP）</param>
    public static string Address(IPAddress address) =>
        new[] { address }
            .Where(one => one.IsIPv4MappedToIPv6)
            .Select(one => one.MapToIPv4())
            .DefaultIfEmpty(address)
            .First()
            .ToString();

    /// <summary>票根的 SHA-256；空的票根也算一個雜湊，不會對到任何一張票</summary>
    /// <param name="secret">票根</param>
    public static byte[] Hash(string? secret) =>
        SHA256.HashData(Encoding.UTF8.GetBytes(string.Concat(secret)));

    #endregion

    #region 模型

    /// <summary>認出來的那一位</summary>
    public class Signed
    {
        /// <summary>帳號編號（principal.id）</summary>
        public int account_id { get; set; }

        /// <summary>人員 AD；長度照資料表欄位的定義</summary>
        [StringLength(40)]
        public string employee_no { get; set; } = string.Empty;

        /// <summary>姓名</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>信箱</summary>
        [StringLength(255)]
        public string email { get; set; } = string.Empty;

        /// <summary>這一張票的編號（那一筆登入的 code）</summary>
        [StringLength(64)]
        public string code { get; set; } = string.Empty;
    }

    #endregion
}

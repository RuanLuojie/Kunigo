using System.Security.Claims;

namespace Kunigo.Security.Ticket;

/// <summary>讀登入身分上的每一欄：控制器、畫面、事件紀錄共用</summary>
public static class ClaimsExtensions
{
    /// <summary>宣告名稱：票的編號（那一筆登入的 code）</summary>
    public const string TicketClaim = "ticket";

    /// <summary>宣告名稱：人員 AD</summary>
    public const string EmployeeClaim = "employee_no";

    /// <summary>登入的帳號編號；沒登入是 0</summary>
    /// <param name="user">登入身分</param>
    public static int AccountId(this ClaimsPrincipal user) =>
        Convert.ToInt32(user.FindFirstValue(ClaimTypes.NameIdentifier));

    /// <summary>這一次拿著的票的編號；沒登入是空的</summary>
    /// <param name="user">登入身分</param>
    public static string Ticket(this ClaimsPrincipal user) =>
        string.Concat(user.FindFirstValue(TicketClaim));

    /// <summary>公司信箱（登入用的那一個）；沒登入是空字串</summary>
    /// <param name="user">登入身分</param>
    public static string Email(this ClaimsPrincipal user) =>
        string.Concat(user.FindFirstValue(ClaimTypes.Email));

    /// <summary>人員 AD；沒登入是空</summary>
    /// <param name="user">登入身分</param>
    public static string? EmployeeNo(this ClaimsPrincipal user) =>
        user.FindFirstValue(EmployeeClaim);
}

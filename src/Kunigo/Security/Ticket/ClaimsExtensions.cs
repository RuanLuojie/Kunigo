using System.Security.Claims;

namespace Kunigo.Security.Ticket;

/// <summary>登入身分欄位：讓控制器、畫面、事件紀錄讀出登入的是誰</summary>
public static class ClaimsExtensions
{
    /// <summary>票編號宣告：登入身分上記這次登入編號的那一欄</summary>
    public const string TicketClaim = "ticket";

    /// <summary>人員 AD 宣告：登入身分上記人員編號的那一欄</summary>
    public const string EmployeeClaim = "employee_no";

    /// <summary>裝置名稱宣告：登入身分上記這次登入用哪一台裝置的那一欄</summary>
    public const string DeviceClaim = "device";

    /// <summary>帳號編號：登入那一位的 principal.id</summary>
    public static int AccountId(this ClaimsPrincipal user) =>
        Convert.ToInt32(user.FindFirstValue(ClaimTypes.NameIdentifier));

    /// <summary>票編號：這次登入的編號</summary>
    public static string Ticket(this ClaimsPrincipal user) =>
        string.Concat(user.FindFirstValue(TicketClaim));

    /// <summary>裝置名稱：這次登入用的裝置</summary>
    public static string Device(this ClaimsPrincipal user) =>
        string.Concat(user.FindFirstValue(DeviceClaim));

    /// <summary>公司信箱：登入那一位的信箱</summary>
    public static string Email(this ClaimsPrincipal user) =>
        string.Concat(user.FindFirstValue(ClaimTypes.Email));

    /// <summary>人員 AD：登入那一位的人員編號</summary>
    public static string? EmployeeNo(this ClaimsPrincipal user) =>
        user.FindFirstValue(EmployeeClaim);
}

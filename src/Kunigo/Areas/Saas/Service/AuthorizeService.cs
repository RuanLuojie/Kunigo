using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>登入這個主題的傳遞：控制器收到的值換成 Logic 收的形狀交過去，Logic 的結果原樣交回控制器</summary>
/// <remarks>只傳資料：不決定要查什麼、算什麼、寫什麼，那些在 Logic；不碰資料庫也不碰 HttpContext。</remarks>
public class AuthorizeService(AuthorizeLogic logic)
{
    #region 登入頁

    /// <summary>打開登入頁：這台瀏覽器拿著的票走到哪一步</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    /// <param name="join">要不要直接打開輸入加入碼那一段</param>
    public AuthorizeLogic.GatePage LoadGate(string? secret, string address, bool join) =>
        logic.Gate(secret, address, join);

    /// <summary>登入：寫一筆登入、發票</summary>
    /// <param name="data">表單上的信箱、密碼</param>
    /// <param name="arrival">這一次請求從哪裡來</param>
    /// <param name="cancellationToken">取消</param>
    public Task<AuthorizeLogic.Issued> LoadLoggedInAsync(AuthorizeLogic.LoginInput data, AuthorizeLogic.Arrival arrival, CancellationToken cancellationToken) =>
        logic.Login(data, arrival, cancellationToken);

    /// <summary>第一台裝置輸入加入碼</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    /// <param name="joinCode">輸入的加入碼</param>
    public AuthorizeLogic.GatePage LoadJoined(string? secret, string address, string? joinCode) =>
        logic.Join(secret, address, joinCode);

    /// <summary>登出這一張票</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="ticket">這一次拿著的票的編號</param>
    public void LoadLoggedOut(string? employeeNo, string ticket) =>
        logic.Logout(employeeNo, ticket);

    #endregion

    #region 登出所有裝置

    /// <summary>登出所有裝置</summary>
    /// <param name="token">信上的權杖</param>
    public AuthorizeLogic.NotMePage LoadLoggedOutAll(string? token) =>
        logic.LogoutAll(token);

    #endregion

    /// <summary>第一次使用頁：已經有人員就不開放</summary>
    public bool LoadStarted() =>
        logic.HasStarted();

    /// <summary>第一次使用：建公司和第一位人員，登入、核准這台裝置</summary>
    public Task<AuthorizeLogic.StartResult> LoadStartedAsync(AuthorizeLogic.StartInput data, AuthorizeLogic.Arrival arrival, string site, CancellationToken cancellationToken) =>
        logic.Start(data, arrival, site, cancellationToken);
}

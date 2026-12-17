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
    public AuthorizeLogic.GatePage LoadGate(string? secret, string address) =>
        logic.Gate(secret, address);

    /// <summary>登入：寫一筆登入、發票</summary>
    /// <param name="data">表單上的信箱、密碼</param>
    /// <param name="arrival">這一次請求從哪裡來</param>
    /// <param name="cancellationToken">取消</param>
    public Task<AuthorizeLogic.Issued> LoadLoggedInAsync(AuthorizeLogic.LoginInput data, AuthorizeLogic.Arrival arrival, CancellationToken cancellationToken) =>
        logic.Login(data, arrival, cancellationToken);

    /// <summary>登出這台瀏覽器拿著的票</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    public void LoadLoggedOut(string? secret, string address) =>
        logic.Logout(secret, address);

    #endregion

    #region 登出所有裝置

    /// <summary>登出所有裝置</summary>
    /// <param name="token">信上的權杖</param>
    public AuthorizeLogic.NotMePage LoadLoggedOutAll(string? token) =>
        logic.LogoutAll(token);

    #endregion

    #region 設定密碼

    /// <summary>設定密碼頁：連結還能不能用</summary>
    /// <param name="code">連結上的權杖</param>
    public AuthorizeLogic.SetupPage LoadSetup(string? code) =>
        logic.Setup(code);

    /// <summary>設定密碼：換密碼、登入、這台裝置加入</summary>
    public Task<AuthorizeLogic.SetupResult> LoadSetUpAsync(AuthorizeLogic.SetupInput data, AuthorizeLogic.Arrival arrival, CancellationToken cancellationToken) =>
        logic.SetUp(data, arrival, cancellationToken);

    #endregion

    /// <summary>第一次使用頁：已經有人員就不開放</summary>
    public bool LoadStarted() =>
        logic.HasStarted();

    /// <summary>第一次使用：建公司和第一位人員，登入、核准這台裝置</summary>
    public Task<AuthorizeLogic.StartResult> LoadStartedAsync(AuthorizeLogic.StartInput data, AuthorizeLogic.Arrival arrival, string site, CancellationToken cancellationToken) =>
        logic.Start(data, arrival, site, cancellationToken);
}

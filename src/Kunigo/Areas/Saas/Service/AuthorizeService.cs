using System.Security.Cryptography;
using System.Text;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>登入傳遞：把控制器收到的值交給登入邏輯，結果交回</summary>
public class AuthorizeService(AuthorizeLogic logic)
{
    #region 登入頁

    /// <summary>登入頁狀態：讓登入頁知道該畫哪一段</summary>
    public vw_access_key LoadGate() =>
        logic.Gate();

    /// <summary>登入：讓人員用信箱和密碼拿到票</summary>
    public vw_access_key LoadLoggedIn(string? email, string? password, event_log visit, string secret, string device) =>
        logic.Login(email, password, Login(visit, secret, device));

    /// <summary>登出：結束這台瀏覽器的登入</summary>
    public void LoadLoggedOut() =>
        logic.Logout();

    #endregion

    #region 連結

    /// <summary>連結：讓打開連結的人看到連結能不能用</summary>
    public vw_access_key? LoadLink(string type, string? code) =>
        logic.Link(type, code);

    /// <summary>設定密碼：讓人員設好密碼，這台裝置加入</summary>
    public List<PageData.Fault> LoadSetUp(string? code, string? password, string? again, event_log visit, string secret, string device) =>
        logic.SetUp(code, password, again, Login(visit, secret, device));

    /// <summary>建立公司：讓第一位管理員建好公司和自己的帳號</summary>
    public List<PageData.Fault> LoadStarted(string? code, brand company, principal person, string? password, string? again, event_log visit, string secret, string device) =>
        logic.Start(code, company, person, password, again, Login(visit, secret, device));

    /// <summary>不是我：讓人員從安全信登出每一台裝置，或換回原本的本人信箱</summary>
    public void LoadNotMe(string? token) =>
        logic.NotMe(token);

    #endregion

    #region 形狀

    /// <summary>登入紀錄：把這次請求的 IP、地點、裝置資訊、票根和裝置憑證整理成一筆登入</summary>
    private static access_key Login(event_log visit, string secret, string device) => new()
    {
        type = "login",
        code = Convert.ToHexString(RandomNumberGenerator.GetBytes(16)).ToLowerInvariant(),
        secret_hash = SHA256.HashData(Encoding.UTF8.GetBytes(secret)),
        device_hash = SHA256.HashData(Encoding.UTF8.GetBytes(device)),
        ip_address = visit.ip_address,
        user_agent = new string([.. string.Concat(visit.user_agent).Take(512)]),
        country = visit.country,
        ua_brands = visit.ua_brands,
        ua_full_version = visit.ua_full_version,
        platform = visit.platform,
        platform_version = visit.platform_version,
        mobile = visit.mobile,
        model = visit.model,
        arch = visit.arch,
        bitness = visit.bitness,
        city = visit.city,
        region = visit.region,
        region_code = visit.region_code,
        postal_code = visit.postal_code,
        metro_code = visit.metro_code,
        continent = visit.continent,
        latitude = visit.latitude,
        longitude = visit.longitude,
        timezone = visit.timezone,
    };

    #endregion
}

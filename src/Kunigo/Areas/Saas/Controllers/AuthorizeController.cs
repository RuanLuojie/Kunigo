using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Extensions;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>登入這個主題的每一個請求：登入頁、登入、登出、設定密碼、第一次使用、「登出所有裝置」頁</summary>
/// <remarks>
/// 區域在 BaseController 身上；位址由慣例路由決定，Program.cs 讓這個主題誰都進得來（不經授權）。
/// 打開頁面用 GET；登入、登出、設定密碼都是表單 POST，驗防偽權杖。密碼經 HTTPS 送到站台，瀏覽器不算任何東西。
/// 票根放在只給站台讀的 Cookie（HttpOnly、Secure、SameSite=Strict），關掉瀏覽器就沒了；票只在登入那一次的網段算數。
/// </remarks>
public class AuthorizeController(AuthorizeService sev) : BaseController
{
    #region 登入頁

    /// <summary>打開登入頁：已經放行就轉去原本要去的頁；還在等核准就畫等核准或第一台裝置</summary>
    /// <param name="returnUrl">登入之後要去的頁（只收站內位址）</param>
    [HttpGet]
    public IActionResult Index(string? returnUrl)
    {
        // 還沒有任何人員：先到第一次使用
        if (!sev.LoadStarted())
        {
            return RedirectToAction(nameof(Start));
        }

        var model = sev.LoadGate(Request.Cookies[TicketLogic.CookieName], Address);

        return new[] { model }
            .Where(one => one.screen == "Done")
            .Select(_ => (IActionResult)LocalRedirect(Home(returnUrl)))
            .DefaultIfEmpty(View(model))
            .First();
    }

    /// <summary>登入：信箱、密碼送上來；過了就發票，轉回登入頁看走到哪一步，沒過就留在登入那一段寫原因</summary>
    /// <param name="data">表單上的信箱、密碼</param>
    /// <param name="returnUrl">登入之後要去的頁</param>
    [HttpPost]
    [ActionName(nameof(Index))]
    public async Task<IActionResult> Login([Bind(Prefix = "")] AuthorizeLogic.LoginInput data, string? returnUrl)
    {
        var issued = await sev.LoadLoggedInAsync(data, new AuthorizeLogic.Arrival
        {
            address = Address,
            visit = HttpContext.Visit(),
        }, HttpContext.RequestAborted);

        // 過了：票根交給瀏覽器
        new[] { issued.secret }
            .Where(one => one.Length > 0)
            .ToList()
            .ForEach(one => Response.Cookies.Append(TicketLogic.CookieName, one, new CookieOptions { HttpOnly = true, Secure = true, SameSite = SameSiteMode.Strict, Path = "/" }));

        return new[] { issued.page }
            .Where(one => one.screen != "Login")
            .Select(_ => (IActionResult)RedirectToAction(nameof(Index), new { returnUrl }))
            .DefaultIfEmpty(View(nameof(Index), issued.page))
            .First();
    }

    /// <summary>登出：結束這台瀏覽器拿著的票（放行過的或還在等核准的），清掉票根，回登入頁</summary>
    [HttpPost]
    public IActionResult Logout()
    {
        sev.LoadLoggedOut(Request.Cookies[TicketLogic.CookieName], Address);
        Response.Cookies.Delete(TicketLogic.CookieName, new CookieOptions { HttpOnly = true, Secure = true, SameSite = SameSiteMode.Strict, Path = "/" });

        return RedirectToAction(nameof(Index));
    }

    /// <summary>打開第一次使用頁：已經有人員就轉到登入頁</summary>
    [HttpGet]
    public IActionResult Start() =>
        new[] { sev.LoadStarted() }
            .Where(one => one)
            .Select(_ => (IActionResult)RedirectToAction(nameof(Index)))
            .DefaultIfEmpty(View(new AuthorizeLogic.StartPage()))
            .First();

    /// <summary>第一次使用：建公司和第一位人員；填錯留在這一頁寫每一格的錯，建好就發票、直接進站台，其他回登入頁</summary>
    [HttpPost]
    [ActionName(nameof(Start))]
    public async Task<IActionResult> StartPost([Bind(Prefix = "")] AuthorizeLogic.StartInput data)
    {
        var started = await sev.LoadStartedAsync(data, new AuthorizeLogic.Arrival
        {
            address = Address,
            visit = HttpContext.Visit(),
        }, $"{Request.Scheme}://{Request.Host}{Request.PathBase}", HttpContext.RequestAborted);

        new[] { started.secret }
            .Where(one => one.Length > 0)
            .ToList()
            .ForEach(one => Response.Cookies.Append(TicketLogic.CookieName, one, new CookieOptions { HttpOnly = true, Secure = true, SameSite = SameSiteMode.Strict, Path = "/" }));

        return new[]
            {
                (On: started.page.faults.Count > 0, Go: (Func<IActionResult>)(() => View(nameof(Start), started.page))),
                (On: started.gate.screen == "Done", Go: () => LocalRedirect("/")),
                (On: true, Go: () => RedirectToAction(nameof(Index))),
            }
            .First(one => one.On).Go();
    }

    #endregion

    #region 設定密碼

    /// <summary>打開設定密碼頁（管理員給的設定連結）：連結還能用就畫兩格密碼，不能用只寫原因</summary>
    /// <param name="code">連結上的權杖</param>
    [HttpGet]
    public IActionResult Setup(string? code) =>
        View(sev.LoadSetup(code));

    /// <summary>設定密碼：填錯留在這一頁寫每一格的錯，設好就發票、這台裝置加入、直接進站台</summary>
    [HttpPost]
    [ActionName(nameof(Setup))]
    public async Task<IActionResult> SetupPost([Bind(Prefix = "")] AuthorizeLogic.SetupInput data)
    {
        var done = await sev.LoadSetUpAsync(data, new AuthorizeLogic.Arrival
        {
            address = Address,
            visit = HttpContext.Visit(),
        }, HttpContext.RequestAborted);

        new[] { done.secret }
            .Where(one => one.Length > 0)
            .ToList()
            .ForEach(one => Response.Cookies.Append(TicketLogic.CookieName, one, new CookieOptions { HttpOnly = true, Secure = true, SameSite = SameSiteMode.Strict, Path = "/" }));

        return new[]
            {
                (On: done.page.gone || done.page.faults.Count > 0, Go: (Func<IActionResult>)(() => View(nameof(Setup), done.page))),
                (On: done.gate.screen == "Done", Go: () => LocalRedirect("~/")),
                (On: true, Go: () => RedirectToAction(nameof(Index))),
            }
            .First(one => one.On).Go();
    }

    #endregion

    #region 登出所有裝置

    /// <summary>「登出所有裝置」頁（通知信上「不是我」的連結）：打開只畫一顆鈕，按了才登出，信箱的連結預覽不會觸發</summary>
    /// <param name="token">信上的權杖</param>
    [HttpGet]
    public IActionResult NotMe(string? token) =>
        View(new AuthorizeLogic.NotMePage { token = string.Concat(token) });

    /// <summary>登出所有裝置</summary>
    /// <param name="token">信上的權杖</param>
    [HttpPost]
    [ActionName(nameof(NotMe))]
    public IActionResult NotMeLogout(string? token) =>
        View(nameof(NotMe), sev.LoadLoggedOutAll(token));

    #endregion

    #region 這一次請求

    /// <summary>這一次請求的 IP：通道送來的 CF-Connecting-IP（GuardModule 只收通道的），或連線本身的 IP</summary>
    private string Address => TicketLogic.Address(HttpContext.Connection.RemoteIpAddress!);

    /// <summary>放行之後要去的頁：站內位址才收，否則回首頁</summary>
    /// <param name="returnUrl">登入之前要去的頁</param>
    private string Home(string? returnUrl) =>
        new[] { returnUrl }.Where(one => Url.IsLocalUrl(one)).Select(one => one!).DefaultIfEmpty("/").First();

    #endregion
}

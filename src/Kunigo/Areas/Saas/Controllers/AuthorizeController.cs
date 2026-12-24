using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Extensions;
using Kunigo.Security.Door;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>登入頁：讓人員登入、登出、設定密碼、第一次使用，和從通知信登出所有裝置</summary>
[Area("Saas")]
public class AuthorizeController(AuthorizeService sev, SiteStyleService style) : Controller
{
    #region 登入頁

    /// <summary>開啟頁面：讓人員看到現在該登入、等核准，還是直接進站台</summary>
    [HttpGet]
    public IActionResult Index(string? returnUrl)
    {
        if (style.LoadStyle().is_listed == true)
        {
            Response.Headers.Remove("X-Robots-Tag");
        }

        var model = sev.LoadGate();

        return model.step switch
        {
            "Start" => RedirectToAction(nameof(Start)),
            "Done" => LocalRedirect(Url.IsLocalUrl(returnUrl) ? returnUrl! : "/"),
            _ => View(model.step, model),
        };
    }

    /// <summary>密碼登入（含成功與失敗）：讓人員用公司信箱和密碼拿到這台裝置的票</summary>
    [HttpPost]
    [ActionName(nameof(Index))]
    public IActionResult Login([StringLength(255)] string? email, [StringLength(200)] string? password, string? returnUrl)
    {
        if (!ModelState.IsValid)
        {
            return Index(returnUrl);
        }

        var secret = TicketCookie.NewSecret();
        var ticket = sev.LoadLoggedIn(email, password, HttpContext.Visit(), secret, DeviceCookie.Keep(HttpContext));

        if (ticket.answer != "passed")
        {
            return View(nameof(Login), ticket);
        }

        Response.Cookies.Append(TicketCookie.Name, secret, TicketCookie.Options);

        return RedirectToAction(nameof(Index), new { returnUrl });
    }

    /// <summary>登出：讓人員結束這台瀏覽器的登入</summary>
    [HttpPost]
    public IActionResult Logout()
    {
        sev.LoadLoggedOut();
        Response.Cookies.Delete(TicketCookie.Name, TicketCookie.Options);

        return RedirectToAction(nameof(Index));
    }

    #endregion

    #region 第一次使用

    /// <summary>開啟第一次使用頁面：讓拿到開始使用網址的人建立公司，已經有人員時回登入頁</summary>
    [HttpGet]
    public IActionResult Start(string? code) =>
        sev.LoadGate().step == "Start" ? View(sev.LoadLink("start", code)) : RedirectToAction(nameof(Index));

    /// <summary>建立公司：讓第一位管理員建好公司和自己的帳號，這台裝置直接進站台</summary>
    [HttpPost]
    [ActionName(nameof(Start))]
    public IActionResult StartPost(
        string? code,
        [Bind("name,domain,site", Prefix = "brand")] brand company,
        [Bind("name,email", Prefix = "principal")] principal person,
        [StringLength(200)] string? password,
        [StringLength(200)] string? again)
    {
        Request.Scheme = Uri.TryCreate(company.site, UriKind.Absolute, out var site) ? site.Scheme : Request.Scheme;
        var secret = TicketCookie.NewSecret();
        List<PageData.Fault> faults = ModelState.IsValid
            ? sev.LoadStarted(code, company, person, password, again, HttpContext.Visit(), secret, DeviceCookie.Keep(HttpContext))
            : [];
        faults.ForEach(one => ModelState.AddModelError(one.field, one.message));

        if (!ModelState.IsValid)
        {
            return Start(code);
        }

        Response.Cookies.Append(TicketCookie.Name, secret, TicketCookie.Options);

        return RedirectToAction(nameof(Index));
    }

    #endregion

    #region 設定密碼

    /// <summary>開啟設定密碼頁面：讓拿到設定連結的人員設自己的密碼</summary>
    [HttpGet]
    public IActionResult Setup(string? code) =>
        View(sev.LoadLink("setup", code));

    /// <summary>儲存密碼：讓人員設好密碼，這台裝置同時加入</summary>
    [HttpPost]
    [ActionName(nameof(Setup))]
    public IActionResult SetupPost(string? code, [StringLength(200)] string? password, [StringLength(200)] string? again)
    {
        var secret = TicketCookie.NewSecret();
        List<PageData.Fault> faults = ModelState.IsValid
            ? sev.LoadSetUp(code, password, again, HttpContext.Visit(), secret, DeviceCookie.Keep(HttpContext))
            : [];
        faults.ForEach(one => ModelState.AddModelError(one.field, one.message));

        if (!ModelState.IsValid)
        {
            return Setup(code);
        }

        Response.Cookies.Append(TicketCookie.Name, secret, TicketCookie.Options);

        return RedirectToAction(nameof(Index));
    }

    #endregion

    #region 登出所有裝置

    /// <summary>開啟安全信確認頁面：讓收到安全信的人員按了確認才登出所有裝置、換回原本的本人信箱</summary>
    [HttpGet]
    public IActionResult NotMe(string? token) =>
        View(sev.LoadLink("notice", token));

    /// <summary>安全信登出所有裝置：讓人員從安全信的連結登出自己每一台裝置，或換回原本的本人信箱</summary>
    [HttpPost]
    [ActionName(nameof(NotMe))]
    public IActionResult NotMePressed(string? token)
    {
        sev.LoadNotMe(token);

        return NotMe(token);
    }

    #endregion
}

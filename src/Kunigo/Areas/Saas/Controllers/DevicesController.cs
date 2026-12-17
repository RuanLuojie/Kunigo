using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.WebUtilities;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>我的裝置（外框的角色面板裡）：核准新裝置、撤銷一台</summary>
/// <remarks>清單由外框畫；這裡只收表單，寫完回到原本那一頁，網址帶著那一台讓外框畫出結果。</remarks>
public class DevicesController(DevicesService sev) : BaseController
{
    #region 我的裝置

    /// <summary>核准新裝置：選出新裝置畫面上的數字</summary>
    /// <param name="code">要核准的那一台</param>
    /// <param name="number">選的數字</param>
    /// <param name="returnUrl">送出時所在的那一頁</param>
    [HttpPost]
    public IActionResult Approve(string? code, short number, string? returnUrl)
    {
        sev.LoadApproved(EmployeeNo, User.Ticket(), string.Concat(code), number);

        return LocalRedirect(Back(returnUrl, code));
    }

    /// <summary>撤銷一台，或在核准對話框按「不是我」拒絕這一台</summary>
    /// <param name="code">那一台</param>
    /// <param name="returnUrl">送出時所在的那一頁</param>
    [HttpPost]
    public IActionResult Revoke(string? code, string? returnUrl)
    {
        sev.LoadRevoked(EmployeeNo, string.Concat(code));

        return LocalRedirect(Back(returnUrl, code));
    }

    #endregion

    #region 這一次請求

    /// <summary>回到送出時所在的那一頁，網址帶著那一台；不是站內位址就回首頁</summary>
    /// <param name="returnUrl">送出時所在的那一頁</param>
    /// <param name="code">那一台</param>
    private string Back(string? returnUrl, string? code) =>
        QueryHelpers.AddQueryString(new[] { returnUrl }.Where(one => Url.IsLocalUrl(one)).Select(one => one!).DefaultIfEmpty("/").First(), "device", string.Concat(code));

    #endregion
}

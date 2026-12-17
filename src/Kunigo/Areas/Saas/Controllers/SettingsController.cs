using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>監控台的設定：設定 Kunigo 接的外部服務，存了就生效</summary>
/// <remarks>照控制台：右邊列 Mail、Cloudflare、公司三塊和各自的狀態，按一個，左邊是它的設定。外框在監控台那一頁（Views/Watch/Index.cshtml），每一塊是一支部分視圖，打開時和之後換內容都由同一支畫。
/// 誰進得來由授權（Security/Grant）照功能目錄的監控台的「設定」那顆按鈕決定。</remarks>
public class SettingsController(SettingsService sev) : BaseController
{
    #region 設定

    /// <summary>功能區塊：三塊和各自的狀態</summary>
    /// <param name="at">工作區現在開著的那一個服務</param>
    [HttpGet]
    public IActionResult Picks(string? at) =>
        PartialView("Partials/Index/_Picks", sev.LoadPicks(at));

    /// <summary>Mail 的表單</summary>
    [HttpGet]
    public IActionResult Mail() =>
        PartialView("Partials/Index/_FormDataMail", sev.LoadMail());

    /// <summary>Cloudflare 的表單</summary>
    [HttpGet]
    public IActionResult Cloudflare() =>
        PartialView("Partials/Index/_FormDataCloudflare", sev.LoadCloudflare());


    /// <summary>公司資料的表單</summary>
    [HttpGet]
    public IActionResult Brand() =>
        PartialView("Partials/Index/_FormDataBrand", sev.LoadBrand());

    /// <summary>一個服務最新的紀錄</summary>
    /// <param name="id">哪一個服務</param>
    [HttpGet]
    public IActionResult Log(string? id) =>
        PartialView("Partials/Index/_Log", sev.LoadLog(id));

    /// <summary>Cloudflare 的四個下拉選單：用權杖從 Cloudflare 讀回來</summary>
    /// <param name="input">畫面上的 Cloudflare 設定</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> CloudflareOptions(SettingsLogic.CloudflareInput input, CancellationToken cancellationToken) =>
        PartialView("Partials/Index/_CloudflareOptions", await sev.LoadCloudflareOptions(input, cancellationToken));

    /// <summary>儲存 Mail</summary>
    /// <param name="input">表單送來的每一個寄件服務</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> SaveMail(SettingsLogic.MailInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSavedMail(input, EmployeeNo, cancellationToken));

    /// <summary>儲存 Cloudflare</summary>
    /// <param name="input">表單送來的 Cloudflare 設定</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> SaveCloudflare(SettingsLogic.CloudflareInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSavedCloudflare(input, EmployeeNo, cancellationToken));

    /// <summary>儲存公司資料</summary>
    /// <param name="input">表單送來的公司資料</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> SaveBrand(SettingsLogic.BrandInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSavedBrand(input, EmployeeNo, cancellationToken));

    #endregion
}

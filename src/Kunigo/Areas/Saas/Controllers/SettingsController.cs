using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;
using Kunigo.Security.Door;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>監控台設定：設定 Kunigo 接的外部服務，存了就生效</summary>
public class SettingsController(SettingsService sev, DoorService door) : BaseController
{
    /// <summary>通行證 Cookie：連接外部服務時，去的那一刻記下、回來時要對的通行證放在哪一個 Cookie</summary>
    private const string PassCookie = "kunigo.connect";

    /// <summary>規則表單送來的欄位</summary>
    private const string RuleFields = "id,title,condition,window_amount,window_unit,max_count,group_by,blocks,hold_amount,hold_unit,notice_code";

    /// <summary>通行證 Cookie 設定：網頁程式讀不到、不跨站帶</summary>
    private static CookieOptions PassOptions => new() { HttpOnly = true, SameSite = SameSiteMode.Strict, Path = "/" };

    #region 設定

    /// <summary>查詢服務卡片：管理員看每一個服務現在怎麼樣，按卡片的按鈕連接或打開</summary>
    [HttpGet]
    public IActionResult Picks() =>
        PartialView("Partials/Index/_Picks", sev.LoadPicks());

    /// <summary>開啟寄件服務表單：管理員設定寄信用的 Resend、SMTP</summary>
    [HttpGet]
    public IActionResult Mail() =>
        PartialView("Partials/Index/_FormDataMail", sev.LoadMail());

    /// <summary>開啟 Cloudflare 表單：管理員看連接的帳號、放上 Cloudflare 的每一樣，停用或重新連接</summary>
    [HttpGet]
    public IActionResult Cloudflare()
    {
        ViewData["works"] = sev.LoadWorks();

        return PartialView("Partials/Index/_FormDataCloudflare", sev.LoadCloudflare());
    }

    /// <summary>查詢 Cloudflare 套用狀態：管理員看每一樣放上去了沒，開著時自己更新</summary>
    [HttpGet]
    public IActionResult Works() =>
        PartialView("Partials/Index/_Works", sev.LoadWorks());

    /// <summary>開啟防火牆表單：管理員新增、移除雲端機房，下面看每一條偵測規則</summary>
    [HttpGet]
    public IActionResult Firewall()
    {
        ViewData["rules"] = sev.LoadRules();

        return PartialView("Partials/Index/_FormDataFirewall", sev.LoadClouds());
    }

    /// <summary>查詢防火牆規則：管理員看每一條偵測規則在 Kunigo、Cloudflare 各做什麼，開著時自己更新</summary>
    [HttpGet]
    public IActionResult Rules() =>
        PartialView("Partials/Index/_Rules", sev.LoadRules());

    /// <summary>開啟規則表單：管理員新增、修改一條偵測規則，下面看預計封鎖對象</summary>
    [HttpGet]
    public IActionResult Rule(int id)
    {
        var row = sev.LoadRule(id);
        ViewData["choices"] = sev.LoadChoices();
        ViewData["seen"] = string.IsNullOrEmpty(row?.condition) ? null : sev.LoadRulePreview(row, row.notice_code != null);

        return PartialView("Partials/Index/_FormDataRule", row);
    }

    /// <summary>預覽規則：管理員改規則時，列出過去 24 小時符合紀錄和預計封鎖對象</summary>
    [HttpPost]
    public IActionResult RulePreview([Bind("id,condition,window_amount,window_unit,max_count,group_by,blocks,notice_code", Prefix = "")] vw_detection_rule row, bool mails) =>
        PartialView("Partials/Index/_RulePreview", sev.LoadRulePreview(row, mails));

    /// <summary>開啟公司資料表單：管理員設定信和畫面上用的公司名稱、網域、客服信箱、時區</summary>
    [HttpGet]
    public IActionResult Brand()
    {
        ViewData["zones"] = sev.LoadZones();

        return PartialView("Partials/Index/_FormDataBrand", sev.LoadBrand());
    }

    /// <summary>開啟站台樣式表單：管理員設定站台的標題、標誌、主色、背景</summary>
    [HttpGet]
    public IActionResult Style() =>
        PartialView("Partials/Index/_FormDataStyle", sev.LoadStyle());

    /// <summary>預覽站台樣式：管理員在儲存之前看到畫面會變成什麼樣子</summary>
    [HttpPost]
    public IActionResult StylePreview([Bind("title,description,accent,logo,client_logo,share,wall,wall_color")] site_style row) =>
        PartialView("Partials/Index/_StylePreview", sev.LoadStylePreview(row));

    /// <summary>查詢異動紀錄：管理員看一個服務最近被誰改了什麼</summary>
    [HttpGet]
    public IActionResult Log(string? id) =>
        PartialView("Partials/Index/_Log", sev.LoadLog(id));

    /// <summary>儲存寄件服務：管理員存寄信用的服務裡新增、修改、換順序、移除的那幾個，存了就照新的寄</summary>
    [HttpPost]
    public IActionResult SaveMail([Bind("id,type,position,name,host,port,username,secret_plain,is_active")] List<sender> senders, [Bind("id,position")] List<sender> seats, int[] gone) =>
        Json(sev.LoadSavedMail(senders, seats, gone));

    /// <summary>外部服務前往授權：管理員按「連接」，拿到要去的對方的授權頁，通行證放進瀏覽器</summary>
    [HttpPost]
    public async Task<IActionResult> Connect(string type, int id, CancellationToken cancellationToken)
    {
        var start = await sev.LoadConnect(type, id, $"{Request.Scheme}://{Request.Host}{Request.PathBase}", cancellationToken);
        Response.Cookies.Append(PassCookie, start.cookie, PassOptions);

        return Json(start.answer);
    }

    /// <summary>外部服務完成授權：管理員在對方的頁面同意後回到設定頁，拿對方給的授權碼換成連接</summary>
    [HttpPost]
    public async Task<IActionResult> Link(string? code, string? state, string? error, string? error_description, CancellationToken cancellationToken)
    {
        var answer = await sev.LoadLinked(Request.Cookies[PassCookie], code, state, error, error_description, cancellationToken);
        Response.Cookies.Delete(PassCookie, PassOptions);

        return Json(answer);
    }

    /// <summary>儲存 Cloudflare 設定：管理員啟用、停用 Cloudflare，存了就照新的擋</summary>
    [HttpPost]
    public IActionResult SaveCloudflare(bool is_active) =>
        Json(sev.LoadSavedCloudflare(is_active));

    /// <summary>儲存雲端機房：管理員新增、移除雲端機房，下一個請求就照新的算</summary>
    [HttpPost]
    public IActionResult SaveClouds([Bind("asn")] List<ip_range> clouds, long[] gone) =>
        Json(sev.LoadSavedClouds(clouds, gone));

    /// <summary>儲存規則：管理員新增、修改一條偵測規則，下一個請求就照新的擋</summary>
    [HttpPost]
    public IActionResult SaveRule([Bind(RuleFields, Prefix = "")] vw_detection_rule row, bool mails) =>
        Json(sev.LoadSavedRule(row, mails));

    /// <summary>刪除規則：管理員刪掉一條偵測規則，下一個請求就不照它擋</summary>
    [HttpPost]
    public IActionResult DeleteRule(int id) =>
        Json(sev.LoadDeletedRule(id));

    /// <summary>選用 Cloudflare IP 清單：Cloudflare 的名額用完時，管理員選一份現有的給 Kunigo 用，原本的內容換成黑名單</summary>
    [HttpPost]
    public IActionResult PickList([Bind("list_name")] firewall row) =>
        Json(sev.LoadPickedList(row));

    /// <summary>儲存公司資料：管理員存公司資料，信和畫面照新的寫</summary>
    [HttpPost]
    public IActionResult SaveBrand([Bind("name,domain,support_email,sender,site,time_zone,idle_minutes", Prefix = "")] brand row) =>
        Json(sev.LoadSavedBrand(row));

    /// <summary>取得網域檢查代碼：管理員的瀏覽器走一遍站台網址之前，先拿這一次檢查的代碼</summary>
    [HttpPost]
    public IActionResult AskAddress([StringLength(255)] string? site) =>
        Json(new { code = door.LoadAsk(site) });

    /// <summary>上傳站台樣式圖片：管理員放標誌、分享時的圖、登入頁的背景，儲存之後才用</summary>
    [HttpPost]
    public async Task<IActionResult> StylePicture([Bind("width,height,plate_light,plate_dark", Prefix = "")] site_style about, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadStylePicture(about, file, EmployeeNo, cancellationToken));

    /// <summary>儲存站台樣式：管理員存站台樣式，下一次打開頁面就是新的樣子</summary>
    [HttpPost]
    public IActionResult SaveStyle([Bind("title,description,is_listed,accent,logo,client_logo,share,wall,wall_color")] site_style row) =>
        Json(sev.LoadSavedStyle(row, EmployeeNo));

    #endregion
}

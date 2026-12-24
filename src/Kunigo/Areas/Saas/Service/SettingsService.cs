using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.AspNetCore.DataProtection;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>監控台的設定：把入口收到的值換成 Logic 要的形狀交給 Logic，結果原樣交回</summary>
public class SettingsService(SettingsLogic logic, IDataProtectionProvider keys)
{
    /// <summary>通行證的鎖：連接外部服務時放進瀏覽器的通行證用站台的金鑰鎖，過了時間就打不開</summary>
    private readonly ITimeLimitedDataProtector pass = keys.CreateProtector("settings.connect").ToTimeLimitedDataProtector();

    /// <summary>設定的卡片：每一個服務一張</summary>
    public List<vw_service> LoadPicks() =>
        logic.OpenPicks();

    /// <summary>寄件服務表單：寄信用的服務和它們的順序</summary>
    public List<vw_sender> LoadMail() =>
        logic.OpenMail();

    /// <summary>Cloudflare 表單：連接的帳號、啟用</summary>
    public vw_connection LoadCloudflare() =>
        logic.OpenCloudflare();

    /// <summary>放上 Cloudflare 的：每一樣和它放上去了沒</summary>
    public List<vw_firewall> LoadWorks() =>
        logic.OpenWorks();

    /// <summary>防火牆：每一條偵測規則和它在兩邊各做什麼</summary>
    public List<vw_firewall> LoadRules() =>
        logic.OpenRules();

    /// <summary>規則表單：要改的那一條，新增時是先填好的樣子</summary>
    public vw_detection_rule? LoadRule(int id) =>
        logic.OpenRule(id);

    /// <summary>規則能選的：資料欄位、站台功能、封鎖對象、通知信範本</summary>
    public List<SettingsLogic.Choice> LoadChoices() =>
        logic.OpenChoices();

    /// <summary>存之前先看：還沒存的規則會碰到誰</summary>
    public List<SettingsLogic.Seen> LoadRulePreview(vw_detection_rule row, bool mails) =>
        logic.PreviewRule(row, mails);

    /// <summary>防火牆表單：雲端機房的清單</summary>
    public List<vw_ip_range> LoadClouds() =>
        logic.OpenClouds();

    /// <summary>公司資料表單：公司名稱、網域、客服信箱、寄件人、網址、時區</summary>
    public vw_brand? LoadBrand() =>
        logic.OpenBrand();

    /// <summary>時區的選項：能選的每一個時區</summary>
    public List<SettingsLogic.Zone> LoadZones() =>
        logic.OpenZones();

    /// <summary>服務紀錄：一個服務最近被誰改了什麼</summary>
    public PageQuery.Found<vw_event_log> LoadLog(string? id) =>
        logic.OpenLog(id);

    /// <summary>存寄件服務：新增、修改、換順序、移除的那幾個寄件服務照送來的存</summary>
    public PageData.Answer LoadSavedMail(IReadOnlyList<sender> senders, IReadOnlyList<sender> seats, IReadOnlyList<int> gone) =>
        logic.SaveMail(senders, seats, gone);

    /// <summary>連接：要去的對方的授權頁，通行證鎖成放進瀏覽器的字（10 分鐘內有效）</summary>
    public async Task<SettingsLogic.ConnectStart> LoadConnect(string type, int id, string site, CancellationToken cancellationToken)
    {
        var start = await logic.StartConnect(type, id, site, cancellationToken);
        start.cookie = start.pass == null ? string.Empty : pass.Protect(JsonSerializer.Serialize(start.pass), TimeSpan.FromMinutes(10));

        return start;
    }

    /// <summary>連上：瀏覽器帶回來的通行證打開，連同對方給的授權碼交給 Logic；打不開、過期的通行證是空的</summary>
    public Task<PageData.Answer> LoadLinked(string? cookie, string? code, string? state, string? error, string? reason, CancellationToken cancellationToken)
    {
        SettingsLogic.ConnectPass? held;
        try
        {
            held = JsonSerializer.Deserialize<SettingsLogic.ConnectPass>(pass.Unprotect(string.Concat(cookie)));
        }
        catch (CryptographicException)
        {
            held = null;
        }

        return logic.LinkConnect(held, code, state, error, reason, cancellationToken);
    }

    /// <summary>存 Cloudflare：啟用、停用照送來的存</summary>
    public PageData.Answer LoadSavedCloudflare(bool is_active) =>
        logic.SaveCloudflare(is_active);

    /// <summary>存雲端機房：新增、移除的那幾家雲端機房照送來的存</summary>
    public PageData.Answer LoadSavedClouds(IReadOnlyList<ip_range> clouds, IReadOnlyList<long> gone) =>
        logic.SaveClouds(clouds, gone);

    /// <summary>存規則：一條偵測規則照送來的存</summary>
    public PageData.Answer LoadSavedRule(vw_detection_rule row, bool mails) =>
        logic.SaveRule(row, mails);

    /// <summary>刪除規則：刪掉一條偵測規則</summary>
    public PageData.Answer LoadDeletedRule(int id) =>
        logic.DeleteRule(id);

    /// <summary>選 IP 清單：管理員選一份現有的給 Kunigo 用</summary>
    public PageData.Answer LoadPickedList(firewall row) =>
        logic.PickList(row);

    /// <summary>存公司資料：公司資料照送來的存</summary>
    public PageData.Answer LoadSavedBrand(brand row) =>
        logic.SaveBrand(row);

    /// <summary>站台樣式表單：給畫面現在的樣式和 Kunigo 原本的</summary>
    public List<vw_site_style> LoadStyle() =>
        logic.OpenStyle();

    /// <summary>站台樣式的預覽：給畫面還沒儲存的值畫出來要的</summary>
    public vw_site_style? LoadStylePreview(site_style row) =>
        logic.PreviewStyle(row);

    /// <summary>放一張圖：把上傳的每一個檔讀成位元組交給 Logic</summary>
    public async Task<PageData.Answer> LoadStylePicture(site_style about, IReadOnlyList<IFormFile> files, string who, CancellationToken cancellationToken)
    {
        var pictures = new List<site_style>();
        foreach (var file in files)
        {
            using var content = new MemoryStream();
            await file.CopyToAsync(content, cancellationToken);
            pictures.Add(new site_style { code = file.FileName, content_type = file.ContentType, content = content.ToArray() });
        }

        return logic.PutPicture(about, pictures, who);
    }

    /// <summary>存站台樣式：站台樣式照送來的存</summary>
    public PageData.Answer LoadSavedStyle(site_style row, string who) =>
        logic.SaveStyle(row, who);
}

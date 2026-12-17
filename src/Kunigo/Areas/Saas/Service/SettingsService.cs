using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>監控台的設定：把入口收到的值換成 Logic 要的形狀交給 Logic，結果原樣交回</summary>
public class SettingsService(SettingsLogic logic)
{
    /// <summary>功能區塊：三塊和各自的狀態</summary>
    /// <param name="at">工作區現在開著的那一個服務</param>
    public SettingsLogic.Picks LoadPicks(string? at) =>
        logic.OpenPicks(at);

    /// <summary>Mail 的表單</summary>
    public SettingsLogic.MailForm LoadMail() =>
        logic.OpenMail();

    /// <summary>Cloudflare 的表單</summary>
    public SettingsLogic.CloudflareForm LoadCloudflare() =>
        logic.OpenCloudflare();


    /// <summary>公司資料的表單</summary>
    public SettingsLogic.BrandForm LoadBrand() =>
        logic.OpenBrand();

    /// <summary>一個服務最新的紀錄</summary>
    /// <param name="id">哪一個服務</param>
    public SettingsLogic.LogBoard LoadLog(string? id) =>
        logic.OpenLog(id);

    /// <summary>Cloudflare 的四個下拉選單：用權杖從 Cloudflare 讀回來</summary>
    /// <param name="input">畫面上的 Cloudflare 設定</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<SettingsLogic.CloudflareOptions> LoadCloudflareOptions(SettingsLogic.CloudflareInput input, CancellationToken cancellationToken) =>
        logic.ReadCloudflare(input, cancellationToken);

    /// <summary>儲存 Mail</summary>
    /// <param name="input">表單送來的每一個寄件服務</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSavedMail(SettingsLogic.MailInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.SaveMail(input.senders, actorNo, cancellationToken);

    /// <summary>儲存 Cloudflare</summary>
    /// <param name="input">表單送來的 Cloudflare 設定</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSavedCloudflare(SettingsLogic.CloudflareInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.SaveCloudflare(input, actorNo, cancellationToken);

    /// <summary>儲存公司資料</summary>
    /// <param name="input">表單送來的公司資料</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSavedBrand(SettingsLogic.BrandInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.SaveBrand(input, actorNo, cancellationToken);
}

using System.Xml.Linq;
using Microsoft.AspNetCore.DataProtection.Repositories;
using Models.Access;

namespace Kunigo.Security.Ticket;

/// <summary>站台金鑰資料存取：保護表單防偽權杖的金鑰（Data Protection）讀 vw_site_key、寫 site_key，存在 access 庫，不存在跑站台的機器上</summary>
/// <remarks>Data Protection 是單例、在請求之外呼叫，每次自己開一個範圍拿 AccessDbContext；站台寫的列不屬於任何帳號（account_id 空）。</remarks>
/// <param name="scopes">開範圍拿 AccessDbContext 用</param>
public class SiteKeyStore(IServiceScopeFactory scopes) : IXmlRepository
{
    #region 專用查詢方法

    /// <summary>列表：每一把金鑰與每一次撤銷</summary>
    public List<vw_site_key> QuerySiteKeys()
    {
        using var scope = scopes.CreateScope();

        return [.. scope.ServiceProvider.GetRequiredService<AccessDbContext>().vw_site_keys];
    }

    /// <summary>新增：站台產生的金鑰或撤銷</summary>
    /// <param name="rows">要寫的列</param>
    public void InsertSiteKeyList(IReadOnlyList<site_key> rows)
    {
        using var scope = scopes.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AccessDbContext>();

        db.site_keys.AddRange(rows);
        db.SaveChanges();
    }

    #endregion

    #region Data Protection 呼叫的兩支

    /// <summary>Data Protection 讀回每一把金鑰與每一次撤銷（XML 原樣）</summary>
    public IReadOnlyCollection<XElement> GetAllElements() =>
        [.. QuerySiteKeys().Select(row => XElement.Parse(row.xml!))];

    /// <summary>Data Protection 寫下一把新金鑰或一次撤銷</summary>
    /// <param name="element">金鑰或撤銷的 XML</param>
    /// <param name="friendlyName">名字（key-…、revocation-…）</param>
    public void StoreElement(XElement element, string friendlyName) =>
        InsertSiteKeyList([new site_key
        {
            type = element.Name.LocalName == "revocation" ? "revoke" : "key",
            name = new string([.. friendlyName.Take(100)]),
            xml = element.ToString(SaveOptions.DisableFormatting),
        }]);

    #endregion
}

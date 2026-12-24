using System.Xml.Linq;
using Microsoft.AspNetCore.DataProtection.Repositories;
using Models.Kunigo;

namespace Kunigo.Security.Ticket;

/// <summary>站台金鑰資料：讓表單防偽權杖的金鑰存在資料庫，不存在跑站台的機器上</summary>
public class SiteKeyStore(IServiceScopeFactory scopes) : IXmlRepository
{
    #region 專用查詢方法

    /// <summary>一種金鑰：例如算網址段落的 route</summary>
    public List<vw_site_key> QueryItem(string type)
    {
        using var scope = scopes.CreateScope();

        return [.. scope.ServiceProvider.GetRequiredService<KunigoDbContext>().vw_site_keys.Where(row => row.type == type)];
    }

    /// <summary>金鑰列表：Data Protection 的每一把金鑰和每一次撤銷</summary>
    public List<vw_site_key> QueryItems(IReadOnlyList<string> types)
    {
        using var scope = scopes.CreateScope();

        return [.. scope.ServiceProvider.GetRequiredService<KunigoDbContext>().vw_site_keys.Where(row => types.Contains(row.type!))];
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫站台金鑰：把新金鑰或撤銷存進 site_key</summary>
    public void InsertSiteKeyList(IReadOnlyList<site_key> rows)
    {
        using var scope = scopes.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<KunigoDbContext>();
        db.site_keys.UpdateRange(rows);
        db.SaveChanges();
    }

    #endregion

    #region Data Protection 呼叫的兩支

    /// <summary>讀回金鑰：讓 Data Protection 拿到每一把金鑰和撤銷</summary>
    public IReadOnlyCollection<XElement> GetAllElements() =>
        [.. QueryItems(["key", "revoke"]).Select(row => XElement.Parse(row.content!))];

    /// <summary>存金鑰：讓 Data Protection 存下一把新金鑰或一次撤銷</summary>
    public void StoreElement(XElement element, string friendlyName) =>
        InsertSiteKeyList([new site_key
        {
            type = element.Name.LocalName == "revocation" ? "revoke" : "key",
            name = new string([.. friendlyName.Take(100)]),
            content = element.ToString(SaveOptions.DisableFormatting),
        }]);

    #endregion
}

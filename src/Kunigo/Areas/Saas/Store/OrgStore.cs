using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>組織與人員唯一碰資料庫的型別：讀 vw_principal，寫 principal</summary>
public class OrgStore(SharedDbContext person)
{
    #region 專用查詢方法

    /// <summary>單一：這一種（user、role、organization）裡編號指到的那一列；沒有是空的</summary>
    public vw_principal? QueryPrincipalItem(string type, int id) =>
        person.vw_principals.FirstOrDefault(row => row.type == type && row.id == id);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一頁、要用的欄；一共幾筆由資料庫數</summary>
    public PageQuery.Found<vw_principal> QueryPrincipalItems(PageQuery.Search search, Expression<Func<vw_principal, vw_principal>>? shape = null) =>
        PageQuery.Find(person.vw_principals, search, shape);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>principal 的寫入：編號是 0 的新增，有編號的整列換成送來的值；密碼的印鑑只有資料庫自己寫，不換</summary>
    public void InsertPrincipalList(IReadOnlyList<principal> rows)
    {
        person.principals.UpdateRange(rows);
        rows.Where(row => row.id > 0).ToList().ForEach(row => person.Entry(row).Property(one => one.password_hash).IsModified = false);
        person.SaveChanges();
    }

    /// <summary>誰能用：一個畫面給一個角色或拿掉，只動這一個畫面；回角色的名稱，角色或畫面不在了是空的</summary>
    public string? GivePrincipalAsset(string? role, int page, bool given) =>
        person.Database.SqlQuery<string>($"SELECT principal.give_asset({role}, {page}, {given}) AS \"Value\"").AsEnumerable().FirstOrDefault();

    /// <summary>principal 的刪除：把這幾列刪掉</summary>
    public void DeletePrincipalList(IReadOnlyList<int> ids)
    {
        ids.ToList().ForEach(id => person.Entry(new principal { id = id }).State = EntityState.Deleted);
        person.SaveChanges();
    }

    #endregion
}

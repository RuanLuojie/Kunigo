using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>註冊用信箱唯一碰資料庫的型別：讀 vw_address，寫 address</summary>
public class TestMailStore(SharedDbContext edge)
{
    /// <summary>註冊用信箱頁的列：現在有的註冊用信箱、刪掉的、能拿註冊用信箱的人</summary>
    private static readonly List<string> Kinds = ["mailbox", "removed", "person"];

    #region 統一的查詢來源

    /// <summary>查詢來源：vw_address 裡註冊用信箱頁要的那幾種列</summary>
    private IQueryable<vw_address> ValidRows => edge.vw_addresses.Where(row => Kinds.Contains(row.type!));

    #endregion

    #region 專用查詢方法

    /// <summary>單一：編號指到的那一列；沒有是空的</summary>
    public vw_address? QueryMailboxItem(Guid id) =>
        ValidRows.FirstOrDefault(row => row.id == id);

    /// <summary>列表：vw_address 裡對得上每一個條件的列（現在有的註冊用信箱、刪掉的、能拿註冊用信箱的人），照指定的欄排好，只拿其中一頁、要用的欄</summary>
    public PageQuery.Found<vw_address> QueryMailboxItems(PageQuery.Search search, Expression<Func<vw_address, vw_address>> shape) =>
        PageQuery.Find(ValidRows, search, shape);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>address 的寫入：編號是空的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    public void InsertAddressList(IReadOnlyList<address> rows)
    {
        edge.addresses.UpdateRange(rows);
        edge.SaveChanges();
    }

    /// <summary>address 的刪除：把這幾列刪掉</summary>
    public void DeleteAddressList(IReadOnlyList<Guid> ids)
    {
        ids.ToList().ForEach(id => edge.Entry(new address { id = id }).State = EntityState.Deleted);
        edge.SaveChanges();
    }

    #endregion
}

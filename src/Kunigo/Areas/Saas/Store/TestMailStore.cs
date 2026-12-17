using Microsoft.EntityFrameworkCore;
using Models.Edge;

namespace Kunigo.Areas.Saas.Store;

/// <summary>註冊用信箱唯一碰資料庫的型別：讀 edge 庫的 vw_mailbox，寫 address</summary>
/// <remarks>轉寄規則不在這裡建：這裡只寫「開了一個註冊用信箱」「刪了一個註冊用信箱」，Kunigo.EdgeJob 照 vw_address 交給 Cloudflare。
/// 看得到哪幾列由資料庫的 Row-Level Security 決定。</remarks>
public class TestMailStore(EdgeDbContext edge)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一列（現在有的註冊用信箱是開它的那一列，剛刪掉的是刪除的那一列）；沒有是空的</summary>
    /// <param name="id">那一列的編號</param>
    public vw_mailbox? QueryMailboxItem(Guid id) =>
        edge.vw_mailboxes.FirstOrDefault(row => row.id == id);

    /// <summary>列表：vw_mailbox 裡對得上每一個條件的列（現在有的註冊用信箱、剛刪掉還能復原的、能拿註冊用信箱的人），照指定的欄排好，只拿其中一頁</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁</param>
    public PageQuery.Found<vw_mailbox> QueryMailboxItems(PageQuery.Search search) =>
        PageQuery.Find(edge.vw_mailboxes, search);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>address 的寫入：編號是空的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertAddressList(IReadOnlyList<address> rows)
    {
        var ids = rows.Where(row => row.id != Guid.Empty).Select(row => row.id).ToList();
        var held = edge.addresses.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            edge.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            edge.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是空的是新的
        edge.addresses.AddRange(rows.Where(row => row.id == Guid.Empty));

        edge.SaveChanges();
    }

    /// <summary>address 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeleteAddressList(IReadOnlyList<Guid> ids) =>
        edge.addresses.Where(row => ids.Contains(row.id)).ExecuteDelete();

    #endregion
}

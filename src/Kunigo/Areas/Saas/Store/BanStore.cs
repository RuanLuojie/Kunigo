using Microsoft.Extensions.Caching.Memory;
using Models.Event;
using Kunigo.Security.Block;

namespace Kunigo.Areas.Saas.Store;

/// <summary>黑名單唯一碰資料庫的型別：讀 event 庫的 vw_block_list，寫 block_list</summary>
/// <remarks>寫完把擋人用的那份快取（Security/Block/BlockStore）丟掉，下一個請求就照新的名單；Cloudflare 由 Kunigo.EdgeJob 收到資料庫的通知後同步。</remarks>
public class BanStore(EventDbContext db, IMemoryCache cache)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一筆（含已經到期或解除的）；沒有是空的</summary>
    /// <param name="id">那一筆的編號</param>
    public vw_block_list? QueryBlockItem(int id) =>
        db.vw_block_lists.FirstOrDefault(row => row.id == id);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一頁</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁</param>
    public PageQuery.Found<vw_block_list> QueryBlockItems(PageQuery.Search search) =>
        PageQuery.Find(db.vw_block_lists, search);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>block_list 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertBlockListList(IReadOnlyList<block_list> rows)
    {
        var ids = rows.Select(row => row.id).ToList();
        var held = db.block_lists.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        db.block_lists.AddRange(rows.Where(row => row.id == 0));

        db.SaveChanges();
        cache.Remove(BlockStore.CacheKey);
    }

    #endregion
}

using System.Linq.Expressions;
using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>黑名單唯一碰資料庫的型別：讀 vw_block_list，寫 block_list</summary>
public class BanStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一筆（含已經到期或解除的）；沒有是空的</summary>
    public vw_block_list? QueryBlockItem(int id) =>
        db.vw_block_lists.FirstOrDefault(row => row.id == id);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一頁、要用的欄</summary>
    public PageQuery.Found<vw_block_list> QueryBlockItems(PageQuery.Search search, Expression<Func<vw_block_list, vw_block_list>>? shape = null) =>
        PageQuery.Find(db.vw_block_lists, search, shape);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>block_list 的寫入：每一列都是新的一次決定，寫了就不改</summary>
    public void InsertBlockListList(IReadOnlyList<block_list> rows)
    {
        db.block_lists.AddRange(rows);
        db.SaveChanges();
    }

    #endregion
}

using Models.Shared;

namespace Kunigo.Areas.Saas.Store;

/// <summary>外框的資料：讀 vw_principal，給外框畫帳號列和角色</summary>
public class LayoutStore(SharedDbContext db)
{
    #region 專用查詢方法

    /// <summary>列表：登入的那一位的帳號列與每一個角色的種類、名稱</summary>
    public List<vw_principal> QueryLayoutItems() =>
        [.. db.vw_principals.Where(row => row.self_order != null).OrderBy(row => row.self_order).Select(row => new vw_principal { type = row.type, name = row.name })];

    #endregion
}

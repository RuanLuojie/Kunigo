using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>外框：登入的那一位能用哪些功能、他的帳號與角色、閒置多久登出</summary>
public class LayoutLogic(LayoutStore store, GrantStore grants, BrandStore brands)
{
    /// <summary>功能選單：他有授權的部門（module）、群組（group）、畫面（page），照目錄的順序</summary>
    public List<vw_asset_registry> Menu() =>
        [.. grants.QueryGrantItems().Where(row => row.type == "asset" && row.in_menu == true)];

    /// <summary>帳號列：他自己那一列（user）與他持有的每一個角色（role）</summary>
    public List<vw_principal> People() =>
        store.QueryLayoutItems();

    /// <summary>復原的時限：刪掉、停用之後幾秒內按得到「復原」</summary>
    public int Undo() =>
        brands.QueryBrandItem()!.undo_seconds!.Value;

    /// <summary>閒置登出時間：公司資料設定的分鐘數</summary>
    public int Idle() =>
        brands.QueryBrandItem()!.idle_minutes!.Value;
}

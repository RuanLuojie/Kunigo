using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>目錄管理：管理員排左邊功能選單的目錄、畫面，名稱、圖示、順序、顯不顯示</summary>
public class CatalogLogic(CatalogStore store, GrantStore grants, OrgStore people)
{
    /// <summary>紀錄頁代號：目錄管理的紀錄在 vw_event_log 的 page</summary>
    private const string PageKey = "catalog";

    #region 目錄管理

    /// <summary>目錄樹：管理員看每個目錄、畫面照功能選單的順序，和整份有幾個目錄、畫面</summary>
    public List<vw_asset_registry> Open() =>
        [.. grants.QueryGrantItems().Where(row => row.type == "catalog" && row.asset_type != "component")];

    /// <summary>項目設定：第一列是選到的那一項（還沒選的是第一個畫面），後面是它的每一顆按鈕、畫面能放進的每一個目錄、誰能用；別人剛移除的是零列</summary>
    public List<vw_asset_registry> Look(int? id)
    {
        var rows = grants.QueryCatalogItems(id);

        return id == null || rows.Any(row => row.asset_id == id) ? rows : [];
    }

    /// <summary>存一格：管理員改了名稱、圖示、顯示、目錄、網址或權限 ID 就存；換目錄排到新目錄的最後</summary>
    public PageData.Answer Save(vw_asset_registry sent)
    {
        var id = sent.asset_id.GetValueOrDefault();
        var row = PageData.Row<asset_registry>(grants.QueryCatalogItem(id)?.row_text, sent);
        row.id = id;
        row.sort_order = sent.parent_code == null ? row.sort_order : null;
        store.InsertAssetRegistryList([row]);

        var now = grants.QueryCatalogItem(id)!;

        return PageData.Answer.Success($"存好了「{now.title}」", id.ToString(), now.title);
    }

    /// <summary>新增目錄：管理員在功能選單最下面加一個顯示中的目錄</summary>
    public PageData.Answer AddFolder(string? name)
    {
        var row = new asset_registry { type = "module", title = string.Concat(name), icon = "folder", is_active = true };
        store.InsertAssetRegistryList([row]);

        var now = grants.QueryCatalogItem(row.id)!;

        return PageData.Answer.Success($"加了目錄「{now.title}」", row.id.ToString(), now.title);
    }

    /// <summary>新增畫面：管理員在選到的目錄最後加一個隱藏中的畫面</summary>
    public PageData.Answer AddPage(int id, string? name)
    {
        var row = new asset_registry { type = "page", title = string.Concat(name), icon = "file-text", parent_code = grants.QueryCatalogItem(id)?.code, is_active = false };
        store.InsertAssetRegistryList([row]);

        var now = grants.QueryCatalogItem(row.id)!;

        return PageData.Answer.Success($"加了畫面「{now.title}」到「{now.parent_title}」，填好網址和權限 ID 再打開「顯示」", row.id.ToString(), now.title);
    }

    /// <summary>上移：管理員把一項在同一層往前移一個</summary>
    public PageData.Answer Up(int id)
    {
        store.MoveAssetRegistry(id, -1);
        var now = grants.QueryCatalogItem(id)!;

        return PageData.Answer.Success($"「{now.title}」排到第 {now.place} 個", id.ToString(), now.title);
    }

    /// <summary>下移：管理員把一項在同一層往後移一個</summary>
    public PageData.Answer Down(int id)
    {
        store.MoveAssetRegistry(id, 1);
        var now = grants.QueryCatalogItem(id)!;

        return PageData.Answer.Success($"「{now.title}」排到第 {now.place} 個", id.ToString(), now.title);
    }

    /// <summary>拖曳放下：管理員把畫面放進目錄排到最後，或把一項放到同一種的另一項的位置</summary>
    public PageData.Answer Drop(int id, int target)
    {
        store.DropAssetRegistry(id, target);
        var now = grants.QueryCatalogItem(id)!;

        return PageData.Answer.Success($"搬好了「{now.title}」", id.ToString(), now.title);
    }

    /// <summary>加角色：管理員讓一個角色能用這個畫面，裡面的按鈕全部能按</summary>
    public PageData.Answer Give(int id, string? role)
    {
        var held = people.GivePrincipalAsset(role, id, true);
        var page = grants.QueryCatalogItem(id);

        return held == null ? PageData.Answer.Gone() : PageData.Answer.Success($"「{held}」能用「{page!.title}」了", id.ToString(), page!.title);
    }

    /// <summary>拿掉角色：管理員讓一個角色不能再用這個畫面</summary>
    public PageData.Answer Take(int id, string? role)
    {
        var held = people.GivePrincipalAsset(role, id, false);
        var page = grants.QueryCatalogItem(id);

        return held == null ? PageData.Answer.Gone() : PageData.Answer.Success($"「{held}」不能用「{page!.title}」了", id.ToString(), page!.title);
    }

    /// <summary>移除：管理員打出名稱，把一項和它底下每一層刪掉，授權跟著拿掉</summary>
    public PageData.Answer Remove(int id, string? name)
    {
        var held = store.RemoveAssetRegistry(id, name);

        return PageData.Answer.Success($"已移除「{held}」", null, held);
    }

    #endregion
}

using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>目錄管理：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class CatalogService(CatalogLogic logic)
{
    /// <summary>目錄樹：每個目錄、畫面照功能選單的順序</summary>
    public List<vw_asset_registry> LoadTree() => logic.Open();

    /// <summary>項目設定：選到的目錄或畫面的每一格</summary>
    public List<vw_asset_registry> LoadItem(int? id) => logic.Look(id);

    /// <summary>存一格：改了的那一格存起來</summary>
    public PageData.Answer LoadSaved(vw_asset_registry row) =>
        logic.Save(row);

    /// <summary>新增目錄：功能選單最下面加一個目錄</summary>
    public PageData.Answer LoadAdded(string? name) =>
        logic.AddFolder(name);

    /// <summary>新增畫面：選到的目錄最後加一個畫面</summary>
    public PageData.Answer LoadAddedPage(int id, string? name) =>
        logic.AddPage(id, name);

    /// <summary>上移：同一層往前移一個</summary>
    public PageData.Answer LoadRaised(int id) =>
        logic.Up(id);

    /// <summary>下移：同一層往後移一個</summary>
    public PageData.Answer LoadLowered(int id) =>
        logic.Down(id);

    /// <summary>拖曳放下：搬到放下的位置</summary>
    public PageData.Answer LoadDropped(int id, int target) =>
        logic.Drop(id, target);

    /// <summary>加角色：這個角色能用這個畫面</summary>
    public PageData.Answer LoadGiven(int id, string? role) =>
        logic.Give(id, role);

    /// <summary>拿掉角色：這個角色不能再用這個畫面</summary>
    public PageData.Answer LoadTaken(int id, string? role) =>
        logic.Take(id, role);

    /// <summary>移除：連同底下每一層刪掉</summary>
    public PageData.Answer LoadRemoved(int id, string? name) =>
        logic.Remove(id, name);
}

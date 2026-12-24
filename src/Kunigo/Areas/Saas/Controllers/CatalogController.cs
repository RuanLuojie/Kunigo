using Microsoft.AspNetCore.Mvc;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>目錄管理：管理員排左邊的功能選單：目錄、畫面</summary>
public class CatalogController(CatalogService sev) : BaseController
{
    /// <summary>開啟頁面：管理員排左邊功能選單的目錄和畫面</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>查詢目錄樹：管理員看每個目錄、畫面照功能選單的順序排好</summary>
    [HttpGet]
    public IActionResult Tree() =>
        PartialView("Partials/Index/_Tree", sev.LoadTree());

    /// <summary>開啟項目設定：管理員看選到的目錄或畫面的每一格設定</summary>
    [HttpGet]
    public IActionResult Item(int? at) =>
        PartialView("Partials/Index/_FormDataItem", sev.LoadItem(at));

    /// <summary>儲存項目設定：管理員改了名稱、圖示、目錄、網址、權限 ID 或顯示就存起來</summary>
    [HttpPost]
    public IActionResult Save([Bind("asset_id,title,icon,parent_code,url,code,is_active")] vw_asset_registry row) =>
        Json(sev.LoadSaved(row));

    /// <summary>新增目錄：管理員在功能選單最下面加一個目錄</summary>
    [HttpPost]
    public IActionResult AddFolder(string? name) =>
        Json(sev.LoadAdded(name));

    /// <summary>新增畫面：管理員在選到的目錄最後加一個畫面</summary>
    [HttpPost]
    public IActionResult AddPage(int id, string? name) =>
        Json(sev.LoadAddedPage(id, name));

    /// <summary>上移項目：管理員把一項在同一層往前移一個</summary>
    [HttpPost]
    public IActionResult Up(int id) =>
        Json(sev.LoadRaised(id));

    /// <summary>下移項目：管理員把一項在同一層往後移一個</summary>
    [HttpPost]
    public IActionResult Down(int id) =>
        Json(sev.LoadLowered(id));

    /// <summary>拖曳移動項目：管理員把一項拖到別的位置或別的目錄</summary>
    [HttpPost]
    public IActionResult Drop(int id, int target) =>
        Json(sev.LoadDropped(id, target));

    /// <summary>加入角色權限：管理員讓一個角色能用這個畫面</summary>
    [HttpPost]
    public IActionResult Give(int id, string? role) =>
        Json(sev.LoadGiven(id, role));

    /// <summary>移除角色權限：管理員讓一個角色不能再用這個畫面</summary>
    [HttpPost]
    public IActionResult Take(int id, string? role) =>
        Json(sev.LoadTaken(id, role));

    /// <summary>移除項目：管理員把一項和它底下每一層一起刪掉</summary>
    [HttpPost]
    public IActionResult Remove(int id, string? name) =>
        Json(sev.LoadRemoved(id, name));
}

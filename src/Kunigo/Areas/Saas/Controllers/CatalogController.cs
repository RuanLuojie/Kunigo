using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>目錄管理（管理）：管理員排左邊的功能選單：目錄、畫面</summary>
/// <remarks>目錄樹和設定各是一支部分視圖，做完一件事只換這兩塊。誰進得來由授權（Security/Grant）照功能目錄和每個人的權限擋。</remarks>
public class CatalogController(CatalogService sev) : BaseController
{
    /// <summary>打開目錄管理</summary>
    [HttpGet]
    public IActionResult Index() => View();

    /// <summary>目錄樹</summary>
    [HttpGet]
    public IActionResult Tree() =>
        PartialView("Partials/Index/_Tree", sev.LoadTree());

    /// <summary>選到的那一項的設定</summary>
    /// <param name="at">那一項的編號；空的、不在了是第一項</param>
    [HttpGet]
    public IActionResult Item(int? at) =>
        PartialView("Partials/Index/_FormDataItem", sev.LoadItem(at));

    /// <summary>改了一格就存</summary>
    /// <param name="input">那一項和它現在的每一格</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Save([FromBody] CatalogLogic.SaveInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadSaved(input, EmployeeNo, cancellationToken));

    /// <summary>對目錄樹做一件事：新增、上移、下移、拖曳、移除</summary>
    /// <param name="input">哪一項、做什麼</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Act([FromBody] CatalogLogic.ActInput input, CancellationToken cancellationToken) =>
        Json(await sev.LoadActed(input, EmployeeNo, cancellationToken));
}

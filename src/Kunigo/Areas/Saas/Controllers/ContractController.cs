using Microsoft.AspNetCore.Mvc;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>合約範本：管理員放公司自己的合約，客戶送出申請後系統照它產生合約</summary>
public class ContractController(ContractService sev) : BaseController
{
    /// <summary>開啟頁面：管理員看每一份範本</summary>
    [HttpGet]
    public IActionResult Index() => View(sev.LoadMarks());

    /// <summary>查詢清單：照查詢區的條件、表頭的排序看一頁範本</summary>
    [HttpPost]
    public IActionResult List(PageData.Find find) =>
        Json(sev.LoadSheet(find));

    /// <summary>查詢異動紀錄：看誰在什麼時候放了、改了、刪了哪一份範本</summary>
    [HttpPost]
    public IActionResult Log([Bind("target_no,actor_text,target_name")] vw_event_log find, int skip, int take = 20) =>
        Json(sev.LoadLog(find, skip, take));

    /// <summary>檢查範本檔案：選了檔案還沒儲存時，先看讀到哪些欄位、有沒有寫錯</summary>
    [HttpPost]
    public IActionResult Read(byte[]? content) =>
        Json(sev.LoadRead(content ?? []));

    /// <summary>儲存：新增一份範本，或改名稱、換檔案</summary>
    [HttpPost]
    public IActionResult Save([Bind("id,name,file_name,content")] List<vw_contract> rows) =>
        Json(sev.LoadSaved(rows, EmployeeNo));

    /// <summary>刪除：之後開報價單選不到這一份</summary>
    [HttpPost]
    public IActionResult Delete(long id) =>
        Json(sev.LoadDeleted(id, EmployeeNo));

    /// <summary>復原刪除：在 10 秒內收回剛才的刪除</summary>
    [HttpPost]
    public IActionResult Restore(long id) =>
        Json(sev.LoadRestored(id));

    /// <summary>下載範本檔案：拿到放上去的那個 Word 檔，照著改</summary>
    [HttpGet]
    public IActionResult File(long id) =>
        sev.LoadFile(id) is { } one ? File(one.content!, ContractPaper.Kind, one.file_name) : NotFound();
}

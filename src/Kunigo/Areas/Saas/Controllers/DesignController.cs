using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>Design：客戶在報價之前看自己的樣品、說哪裡要改、確認；公司的人看同一頁</summary>
/// <remarks>不用登入：客戶照網址裡的代號認（key）；公司的人照案件的編號（case），要進得了案件那一頁。
/// 樣品放在隔離的一格裡，拿它的檔時瀏覽器不帶登入，所以公司的人也用一個代號拿。</remarks>
public class DesignController(DesignService sev, GrantService grant) : BaseController
{
    /// <summary>公司的人的 AD；沒登入、進不了案件那一頁的是空字串</summary>
    private string StaffNo => AccountId != 0 && grant.LoadEntry(AccountId, "Pm", "Index") ? EmployeeNo : "";

    /// <summary>打開 Design</summary>
    /// <param name="sent">誰在看哪一個案件、第幾版</param>
    [HttpGet]
    public IActionResult Index(DesignLogic.Sent sent) =>
        Shown("Index", sev.LoadPage(sent, StaffNo));

    /// <summary>最上面那一列的右半：版本和確認</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    [HttpGet]
    public IActionResult Top(DesignLogic.Sent sent) =>
        Shown("Partials/Index/_Top", sev.LoadTop(sent, StaffNo, Url.Action("File")!));

    /// <summary>每一則留言</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    [HttpGet]
    public IActionResult Notes(DesignLogic.Sent sent) =>
        Shown("Partials/Index/_Notes", sev.LoadNotes(sent, StaffNo, Url.Action("File")!));

    /// <summary>樣品裡的一個檔；每一個回答都帶隔離的標頭，直接打開這個網址，裡面的程式也碰不到站台</summary>
    /// <param name="id">誰在看的代號</param>
    /// <param name="no">第幾版</param>
    /// <param name="path">樣品裡的路徑</param>
    [HttpGet]
    public IActionResult Site(string id, int no, string? path)
    {
        var one = sev.LoadSite(id, no, path ?? "", Request.Query.ContainsKey("page"), Url.Action("Site", new { id = "" })!.TrimEnd('/'));

        // 樣品自己也可能用框放別的頁：放在隔離的框裡時，同站的規則擋掉的是它自己
        Response.Headers.Remove("X-Frame-Options");
        Response.Headers.ContentSecurityPolicy = "sandbox allow-scripts allow-forms allow-modals allow-popups allow-popups-to-escape-sandbox";
        Response.Headers.AccessControlAllowOrigin = "*";
        Response.Headers.CacheControl = "private, no-cache";
        Response.StatusCode = one.status;

        return File(one.body, one.type);
    }

    /// <summary>下載留言附的一個檔，或一個不是網頁、圖片的樣品</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="id">那個檔的編號</param>
    [HttpGet]
    public IActionResult File([FromQuery] DesignLogic.Sent sent, [FromRoute] string id) =>
        new[] { sev.LoadFile(sent, id, StaffNo) }.OfType<PmLogic.Upload>().Select(one => (IActionResult)File(one.content, one.type, one.name)).DefaultIfEmpty(NotFound()).First();

    /// <summary>寫一則留言、回覆一則、修改自己寫的</summary>
    /// <param name="sent">誰在看哪一個案件、寫什麼、寫在哪裡</param>
    /// <param name="file">附的檔</param>
    /// <param name="cancellationToken">請求取消</param>
    [HttpPost]
    public async Task<IActionResult> Write([FromForm] DesignLogic.Sent sent, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadWritten(sent, file, StaffNo, cancellationToken));

    /// <summary>刪除自己寫的一則</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則</param>
    [HttpPost]
    public IActionResult Drop([FromForm] DesignLogic.Sent sent) =>
        Json(sev.LoadDropped(sent, StaffNo, "drop"));

    /// <summary>復原剛刪除的一則</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則</param>
    [HttpPost]
    public IActionResult Back([FromForm] DesignLogic.Sent sent) =>
        Json(sev.LoadDropped(sent, StaffNo, "back"));

    /// <summary>公司的人標改好了，或標回還沒改好</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則、標成哪一種</param>
    [HttpPost]
    public IActionResult Done([FromForm] DesignLogic.Sent sent) =>
        Json(sev.LoadDone(sent, StaffNo));

    /// <summary>客戶確認這一版，或取消確認</summary>
    /// <param name="sent">誰在看哪一個案件、確認第幾版、誰確認的</param>
    [HttpPost]
    public IActionResult Agree([FromForm] DesignLogic.Sent sent) =>
        Json(sev.LoadAgreed(sent, StaffNo));

    /// <summary>有東西就畫那一支，沒有就是「這個網址不能用了」</summary>
    /// <param name="view">哪一支畫面</param>
    /// <param name="model">要畫的；網址不能用是空的</param>
    private ViewResult Shown(string view, object? model) =>
        model == null ? View("Gone") : View(view, model);
}

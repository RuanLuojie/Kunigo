using Microsoft.AspNetCore.Mvc;
using Models.Kunigo;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>樣品確認：客戶在報價前看自己的樣品、說哪裡要改、確認；公司的人在同一頁回覆、標為已修改</summary>
public class DesignController(DesignService sev) : BaseController
{
    /// <summary>開啟頁面：客戶用網址、公司的人從案件看同一份樣品</summary>
    [HttpGet]
    public IActionResult Index(string? key, int? @case, int? v)
    {
        if (sev.LoadEntered(key, @case, EmployeeNo, AccountId) is not { } seat || sev.LoadReview(seat) is not { } row)
        {
            return View("Gone");
        }

        ViewData["seat"] = seat;
        ViewData["frame"] = sev.LoadFrame(seat);
        ViewData["priced"] = sev.LoadPriced(seat);
        ViewData["brand"] = sev.LoadBrand();
        ViewData["at"] = v;

        return View("Index", row);
    }

    /// <summary>查詢版本與確認狀態：讓看的人換版本、看出每一頁跟上一版哪裡不同、知道確認到哪一版</summary>
    [HttpGet]
    public IActionResult Top(string? key)
    {
        var seat = sev.LoadSeat(key);
        var versions = sev.LoadVersions(seat);

        if (versions.Count == 0)
        {
            return View("Gone");
        }

        var pages = sev.LoadPages(versions);
        ViewData["seat"] = seat;
        ViewData["pages"] = pages;
        ViewData["unseen"] = sev.LoadUnseen(seat!, pages[0]);
        ViewData["book"] = sev.LoadBook(seat);
        ViewData["review"] = sev.LoadReview(seat);

        return View("Partials/Index/_Top", versions);
    }

    /// <summary>查詢留言：讓客戶和公司的人看每一則留言、回覆和是否已修改</summary>
    [HttpGet]
    public IActionResult Notes(string? key, string? me)
    {
        if (sev.LoadSeat(key) is not { } seat)
        {
            return View("Gone");
        }

        ViewData["seat"] = seat;
        ViewData["me"] = seat.actor_no ?? me;
        ViewData["book"] = sev.LoadBook(seat);
        ViewData["replies"] = sev.LoadReplies(seat);

        return View("Partials/Index/_Notes", sev.LoadNotes(seat));
    }

    /// <summary>開啟報價單：客戶在同一個網址上看給他的那一張和申請表單</summary>
    [HttpGet]
    public IActionResult Quote(string? key)
    {
        var seat = sev.LoadSeat(key);

        if (!sev.LoadPriced(seat) || sev.LoadReview(seat) is not { } row)
        {
            return View("Gone");
        }

        var sheet = sev.LoadSheet(row.quote_id);
        ViewData["seat"] = seat;
        ViewData["sheet"] = sheet;
        ViewData["asks"] = sev.LoadAsks(sheet?.file_id);
        ViewData["brand"] = sev.LoadBrand();

        return View("Partials/Index/_Quote", row);
    }

    /// <summary>送出申請：客戶同意這張報價單，案件成為訂單、合約自己產生</summary>
    [HttpPost]
    public IActionResult Apply(string? key, [Bind("parent_id,answers")] quotation row) =>
        Json(sev.LoadApplied(key, row));

    /// <summary>讀取樣品檔案：讓中間那一格照原樣顯示樣品，樣品裡的程式碰不到站台</summary>
    [HttpGet]
    public IActionResult Site(string id, int no, string? path)
    {
        var one = sev.LoadSite(id, no, path ?? "", Request.Query.ContainsKey("page"), Url.Action("Site", new { id = "" })!.TrimEnd('/'));

        Response.Headers.Remove("X-Frame-Options");
        Response.Headers.ContentSecurityPolicy = "sandbox allow-scripts allow-forms allow-modals allow-popups allow-popups-to-escape-sandbox";
        Response.Headers.AccessControlAllowOrigin = "*";
        Response.Headers.CacheControl = "private, no-cache";
        Response.StatusCode = one.status;

        return File(one.body, one.type);
    }

    /// <summary>下載附件：讓看的人拿到留言附的檔，或不能在頁面上看的樣品</summary>
    [HttpGet]
    public new IActionResult File(string? key, [FromRoute] string id) =>
        sev.LoadFile(key, id) is { content: { } content } one ? File(content, one.content_type!, one.name) : NotFound();

    /// <summary>新增留言：客戶、公司的人指出某一頁的某個地方要怎麼改</summary>
    [HttpPost]
    public async Task<IActionResult> Note(string? key, [Bind("version,guest,name,body,page,screen,spot,x,y")] design row, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadNoted(key, row, file, cancellationToken));

    /// <summary>回覆留言：在一則留言底下接著討論</summary>
    [HttpPost]
    public async Task<IActionResult> Reply(string? key, [Bind("parent_id,guest,name,body")] design row, List<IFormFile> file, CancellationToken cancellationToken) =>
        Json(await sev.LoadReplied(key, row, file, cancellationToken));

    /// <summary>修改留言：寫的人改自己寫的留言或回覆</summary>
    [HttpPost]
    public IActionResult Edit(string? key, [Bind("parent_id,guest,name,body")] design row) =>
        Json(sev.LoadEdited(key, row));

    /// <summary>刪除留言：寫的人拿掉自己寫的一則</summary>
    [HttpPost]
    public IActionResult Drop(string? key, [Bind("parent_id,guest")] design row) =>
        Json(sev.LoadDropped(key, row));

    /// <summary>復原刪除留言：寫的人拿回剛刪除的一則</summary>
    [HttpPost]
    public IActionResult Back(string? key, [Bind("parent_id,guest")] design row) =>
        Json(sev.LoadBack(key, row));

    /// <summary>標記留言完成：公司的人讓客戶知道這一則已經改好</summary>
    [HttpPost]
    public IActionResult Done(string? key, [Bind("parent_id")] design row) =>
        Json(sev.LoadDone(key, row));

    /// <summary>取消留言完成：公司的人收回標錯的已修改</summary>
    [HttpPost]
    public IActionResult Undone(string? key, [Bind("parent_id")] design row) =>
        Json(sev.LoadUndone(key, row));

    /// <summary>確認樣品：客戶告訴公司這一版可以了</summary>
    [HttpPost]
    public IActionResult Agree(string? key, [Bind("version,name")] design row) =>
        Json(sev.LoadAgreed(key, row));

    /// <summary>取消確認樣品：客戶收回對這一版的確認</summary>
    [HttpPost]
    public IActionResult Cancel(string? key) =>
        Json(sev.LoadCancelled(key));
}

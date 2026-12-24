using System.Linq.Expressions;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Models.Kunigo;
using Models.Shared;
using Npgsql;
using Kunigo.Security.Grant;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>樣品確認：客戶在報價前看給過的樣品、說哪裡要改、確認；公司的人在同一頁回覆、標為已修改</summary>
public partial class DesignLogic(DesignStore store, PmStore pm, QuotationStore quotations, ContractStore contracts, BrandStore brands, SiteStyleLogic styles, GrantLogic grants, IMemoryCache cache)
{
    /// <summary>單一內容頁：圖片、說明在中間那一格當一頁顯示用的外框</summary>
    private const string Plain = "<!DOCTYPE html><html lang=\"zh-Hant\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><style>body{margin:0;font:14px/1.6 system-ui,sans-serif}img{display:block;max-width:100%;margin:auto}p{margin:0;padding:3rem 1rem;text-align:center;color:#62666a}</style></head><body>{body}</body></html>";

    /// <summary>一版樣品要用的欄：拆開樣品、列出版本用</summary>
    private static readonly Expression<Func<vw_pm, vw_pm>> Kept = row => new vw_pm
    {
        id = row.id,
        version = row.version,
        name = row.name,
        at_text = row.at_text,
        links = row.links,
        file_ids = row.file_ids,
    };

    #region 打開

    /// <summary>打開樣品確認：客戶用網址上的代號進來，公司的人從案件進來時拿一個自己的代號；進不來是空的</summary>
    public vw_design? Enter(string? key, int? id, string employeeNo, int accountId)
    {
        var pass = new design { type = "pass", request_id = id.GetValueOrDefault(), actor_no = employeeNo, account_id = accountId, key = key };

        try
        {
            store.InsertDesignList(string.IsNullOrEmpty(key) ? [pass] : []);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.RaiseException })
        {
            return null;
        }

        return store.QueryDesignItem("seat", string.Concat(pass.key));
    }

    /// <summary>誰在看：代號是哪一個案件的、是客戶還是公司的人；代號不能用了是空的</summary>
    public vw_design? OpenSeat(string? key) =>
        store.QueryDesignItem("seat", string.Concat(key));

    /// <summary>這個案件：看的人看得到的案件，報價給了沒、能不能確認；進不來的是空的</summary>
    public vw_pm? OpenReview(vw_design? seat) =>
        pm.QueryPmItem("review", string.Concat(seat?.case_id), string.Concat(seat?.key));

    /// <summary>看樣品的代號：中間那一格拿樣品的檔用，誰打開過也記下來</summary>
    public string? OpenFrame(vw_design seat)
    {
        var frame = new design { type = "open", request_id = seat.case_id.GetValueOrDefault(), actor_no = seat.actor_no };
        store.InsertDesignList([frame]);

        return frame.key;
    }

    /// <summary>看不看得到報價單：客戶看得到，公司的人要有報價的權限</summary>
    public bool Priced(vw_design? seat) =>
        seat?.us != true || !grants.Denied("Pm", "Index").Contains("quotation");

    /// <summary>公司：報價單上的公司名稱、多久沒有人操作就登出</summary>
    public vw_brand OpenBrand() =>
        brands.QueryBrandItem()!;

    /// <summary>每一版：看的人看得到的每一版樣品，新的在前</summary>
    public List<vw_pm> OpenVersions(vw_design? seat) =>
        pm.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = string.Concat(seat?.sees) }, new PageQuery.Term { field = nameof(vw_pm.case_id), value = string.Concat(seat?.case_id) }],
            take = 1000,
        }, Kept).rows;

    /// <summary>每一版的頁面：每一頁跟上一版比，寫出有改的、新的</summary>
    public List<List<DesignBundle.Page>> OpenPages(IReadOnlyList<vw_pm> versions)
    {
        var books = versions.Select(one => DesignBundle.Open(cache, one, id => pm.QueryPmItem("file", id)).pages).ToList();

        return [.. books.Select((pages, at) =>
        {
            var old = books.Skip(at + 1).Select(two => two.ToDictionary(page => page.file, page => page.sign)).FirstOrDefault();

            return pages.Select(page => new DesignBundle.Page
            {
                file = page.file,
                name = page.name,
                kind = page.kind,
                href = page.href,
                sign = page.sign,
                mark = old == null || old.GetValueOrDefault(page.file) == page.sign ? "" : old.ContainsKey(page.file) ? "有改" : "新的",
            }).ToList();
        })];
    }

    /// <summary>還沒看過的：最新那一版客戶還沒看過的每一頁，確認前提醒他</summary>
    public string Unseen(vw_design seat, IReadOnlyList<DesignBundle.Page> newest) =>
        string.Join("、", newest
            .Where(page => store.QueryDesignItem("see", $"{seat.case_id}-{Convert.ToHexStringLower(MD5.HashData(Encoding.UTF8.GetBytes(page.file + page.sign)))}") == null)
            .Select(page => page.name));

    /// <summary>現在怎樣：客戶確認到哪一版、還有幾則沒改好；還沒有人用過的是空的</summary>
    public vw_design? OpenBook(vw_design? seat) =>
        store.QueryDesignItem("book", string.Concat(seat?.case_id));

    /// <summary>留言清單：讓客戶和公司的人看每一則留言和是否已修改，舊的在前</summary>
    public List<vw_design> OpenNotes(vw_design seat) =>
        store.QueryDesignItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_design.type), value = "thread" }, new PageQuery.Term { field = nameof(vw_design.key), value = seat.key! }], sort = nameof(vw_design.no), take = 100000 }, row => new vw_design
        {
            id = row.id,
            no = row.no,
            version = row.version,
            state = row.state,
            page = row.page,
            screen = row.screen,
            spot = row.spot,
            x = row.x,
            y = row.y,
            author = row.author,
            who = row.who,
            at_text = row.at_text,
            body = row.body,
            place = row.place,
            picture_ids = row.picture_ids,
            picture_names = row.picture_names,
            file_ids = row.file_ids,
            file_names = row.file_names,
            file_sizes = row.file_sizes,
            can_done = row.can_done,
            can_undone = row.can_undone,
            done_text = row.done_text,
        }).rows;

    /// <summary>回覆：每一則留言底下的討論，舊的在前</summary>
    public List<vw_design> OpenReplies(vw_design seat) =>
        store.QueryDesignItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_design.type), value = "reply" }, new PageQuery.Term { field = nameof(vw_design.case_id), value = string.Concat(seat.case_id) }, new PageQuery.Term { field = nameof(vw_design.gone), value = "false" }], sort = nameof(vw_design.created_at), take = 100000 }, row => new vw_design
        {
            id = row.id,
            note_id = row.note_id,
            author = row.author,
            who = row.who,
            at_text = row.at_text,
            body = row.body,
            picture_ids = row.picture_ids,
            picture_names = row.picture_names,
            file_ids = row.file_ids,
            file_names = row.file_names,
            file_sizes = row.file_sizes,
        }).rows;

    /// <summary>樣品的檔：讓中間那一格照原樣顯示這一版的樣品，客戶看過哪幾頁也記下來</summary>
    public Piece OpenSite(string code, int no, string path, bool page, string root)
    {
        var held = store.QueryDesignItem("frame", code);
        var version = pm.QueryPmItems(new PageQuery.Search
        {
            terms =
            [
                new PageQuery.Term { field = nameof(vw_pm.type), value = string.Concat(held?.sees) },
                new PageQuery.Term { field = nameof(vw_pm.case_id), value = string.Concat(held?.case_id) },
                new PageQuery.Term { field = nameof(vw_pm.version), value = no.ToString() },
            ],
            take = 1,
        }, Kept).rows.FirstOrDefault();
        var book = version == null ? new DesignBundle.Book() : DesignBundle.Open(cache, version, id => pm.QueryPmItem("file", id));
        var asked = book.pages.FirstOrDefault(one => one.file == path);
        var file = asked?.kind == "link" ? null : DesignBundle.Find(book.files, asked?.path ?? path);
        var sheet = asked ?? (file == null ? null : book.pages.FirstOrDefault(one => one.path == file.path));
        var start = $"{root}/{code}/{no}/";

        if (sheet != null && held!.us != true && store.QueryDesignItem("see", $"{held.case_id}-{Convert.ToHexStringLower(MD5.HashData(Encoding.UTF8.GetBytes(sheet.file + sheet.sign)))}") == null)
        {
            store.InsertDesignList([new design { type = "see", request_id = held.case_id!.Value, page = sheet.file, sign = sheet.sign }]);
        }

        Piece Html(int status, string name, string text)
        {
            var script = $"<script data-base=\"{start}\" data-page=\"{Uri.EscapeDataString(name)}\" data-accent=\"{styles.Style().accent}\" data-ink=\"{styles.Style().ink}\">{store.QueryFrameScript()}</script>";
            var own = Rooted().Replace(text.TrimStart('\uFEFF'), one => $"{one.Groups[1].Value}=\"{start}");
            var head = Head().Match(own);

            return new Piece { status = status, type = "text/html; charset=utf-8", body = Encoding.UTF8.GetBytes(head.Success ? own.Insert(head.Index + head.Length, script) : script + own) };
        }

        return (file, sheet) switch
        {
            (_, { kind: not "page" } two) when page => Html(200, two.file, Plain.Replace("{body}", $"<p>{WebUtility.HtmlEncode(two.name)}</p>")),
            ({ } one, _) when DesignBundle.IsHtml(one.path) => Html(200, sheet!.file, Encoding.UTF8.GetString(one.body)),
            ({ } one, { } two) when page => Html(200, two.file, Plain.Replace("{body}", $"<img alt=\"\" src=\"{Uri.EscapeDataString(one.path.Split('/')[^1])}\">")),
            ({ } one, _) when DesignBundle.Extension(one.path) == ".css" => new Piece { type = DesignBundle.TypeOf(one.path), body = Encoding.UTF8.GetBytes(Inside().Replace(Encoding.UTF8.GetString(one.body), two => $"url({two.Groups[1].Value}{start}")) },
            ({ } one, _) => new Piece { type = DesignBundle.TypeOf(one.path), body = one.body },
            _ when DesignBundle.Extension(path) is not ("" or ".html" or ".htm") => new Piece { status = 404, type = "text/plain; charset=utf-8" },
            _ => Html(404, "", Plain.Replace("{body}", "<p>樣品裡還沒有這一頁</p>")),
        };
    }

    /// <summary>下載附檔：讓看的人拿到留言附的檔，或不能在頁面上看的樣品</summary>
    public vw_pm? File(string? key, string id) =>
        pm.QueryPmItem("held", id, string.Concat(key));

    #endregion

    #region 報價單、申請

    /// <summary>報價單：給客戶的那一張；還沒給是空的</summary>
    public vw_quotation? OpenSheet(long? id) =>
        quotations.QueryQuotationItem(id.GetValueOrDefault());

    /// <summary>要填的：客戶在申請表單要填的每一格</summary>
    public List<string> OpenAsks(long? file) =>
        contracts.QueryContractItem("file", file.GetValueOrDefault())?.asks ?? [];

    /// <summary>送出申請：客戶同意這張報價單，案件成為訂單、合約自己產生；沒填好的寫出是哪一格</summary>
    public PageData.Answer Apply(string? key, quotation row)
    {
        var link = store.QueryDesignItem("link", string.Concat(key));
        var faults = quotations.QueryApplyFaults(quotations.QueryQuotationItem(row.parent_id.GetValueOrDefault())?.file_id, string.Concat(row.answers));

        if (faults.Count > 0)
        {
            return new PageData.Answer { kind = "error", message = string.Join("；", faults.Select(one => one.message)), faults = faults };
        }

        row.type = "apply";
        row.request_id = link?.case_id ?? 0;
        quotations.InsertQuotationList([row]);

        return PageData.Answer.Success("已送出申請", string.Concat(link?.case_id));
    }

    #endregion

    #region 留言、確認

    /// <summary>寫留言：客戶、公司的人指出某一頁的某個地方要怎麼改；客戶寫的開發也在對話裡看得到</summary>
    public PageData.Answer WriteNote(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        var version = pm.QueryPmItems(new PageQuery.Search
        {
            terms =
            [
                new PageQuery.Term { field = nameof(vw_pm.type), value = string.Concat(seat?.sees) },
                new PageQuery.Term { field = nameof(vw_pm.case_id), value = string.Concat(seat?.case_id) },
                new PageQuery.Term { field = nameof(vw_pm.version), value = string.Concat(row.version) },
            ],
            take = 1,
        }, Kept).rows.FirstOrDefault();
        var pages = version == null ? [] : DesignBundle.Open(cache, version, id => pm.QueryPmItem("file", id)).pages;

        row.page_name = pages.Where(one => pages.Count > 1 && one.file == row.page).Select(one => one.name).FirstOrDefault();
        row.Inverseparent.Append(row).ToList().ForEach(one =>
        {
            one.type = one == row ? "note" : "file";
            one.request_id = seat?.case_id ?? 0;
            one.actor_no = seat?.actor_no;
        });
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已送出", string.Concat(seat?.case_id));
    }

    /// <summary>回覆留言：在一則留言底下接著討論；客戶寫的開發也在對話裡看得到</summary>
    public PageData.Answer WriteReply(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.Inverseparent.Append(row).ToList().ForEach(one =>
        {
            one.type = one == row ? "reply" : "file";
            one.request_id = seat?.case_id ?? 0;
            one.actor_no = seat?.actor_no;
        });
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已送出", string.Concat(seat?.case_id));
    }

    /// <summary>修改留言：寫的人改自己寫的留言或回覆</summary>
    public PageData.Answer Edit(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.type = "edit";
        row.request_id = seat?.case_id ?? 0;
        row.actor_no = seat?.actor_no;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已送出", string.Concat(seat?.case_id));
    }

    /// <summary>刪除留言：寫的人拿掉自己寫的一則</summary>
    public PageData.Answer Drop(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.type = "drop";
        row.request_id = seat?.case_id ?? 0;
        row.actor_no = seat?.actor_no;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已刪除", string.Concat(seat?.case_id));
    }

    /// <summary>復原留言：寫的人拿回剛刪除的一則</summary>
    public PageData.Answer Back(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.type = "back";
        row.request_id = seat?.case_id ?? 0;
        row.actor_no = seat?.actor_no;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已復原", string.Concat(seat?.case_id));
    }

    /// <summary>標為已修改：公司的人讓客戶知道這一則已經在最新那一版改好</summary>
    public PageData.Answer Done(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.type = "done";
        row.request_id = seat?.case_id ?? 0;
        row.actor_no = seat?.actor_no;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已記下", string.Concat(seat?.case_id));
    }

    /// <summary>標為待修改：公司的人收回標錯的已修改</summary>
    public PageData.Answer Undone(string? key, design row)
    {
        var seat = store.QueryDesignItem("seat", string.Concat(key));
        row.type = "undone";
        row.request_id = seat?.case_id ?? 0;
        row.actor_no = seat?.actor_no;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已記下", string.Concat(seat?.case_id));
    }

    /// <summary>確認樣品：客戶告訴公司這一版可以了，開發也在對話裡看得到</summary>
    public PageData.Answer Agree(string? key, design row)
    {
        var link = store.QueryDesignItem("link", string.Concat(key));
        row.type = "agree";
        row.request_id = link?.case_id ?? 0;
        store.InsertDesignList([row]);

        return PageData.Answer.Success("已記下", string.Concat(link?.case_id));
    }

    /// <summary>取消確認：客戶收回對這一版的確認，開發也在對話裡看得到</summary>
    public PageData.Answer Cancel(string? key)
    {
        var link = store.QueryDesignItem("link", string.Concat(key));
        store.InsertDesignList([new design { type = "cancel", request_id = link?.case_id ?? 0 }]);

        return PageData.Answer.Success("已記下", string.Concat(link?.case_id));
    }

    /// <summary>根路徑連結：找出樣品網頁裡「/」開頭的 src、href、action，讓它們指回這一版樣品</summary>
    [GeneratedRegex("\\b(src|href|action)=\"/(?!/)", RegexOptions.IgnoreCase)]
    private static partial Regex Rooted();

    /// <summary>樣式裡的根路徑：找出樣品樣式裡「/」開頭的 url()，讓它們指回這一版樣品</summary>
    [GeneratedRegex("url\\((['\"]?)/(?!/)", RegexOptions.IgnoreCase)]
    private static partial Regex Inside();

    /// <summary>網頁開頭：找出樣品網頁的 head 標籤，讓中間那一格用的程式放在最前面</summary>
    [GeneratedRegex("<head[^>]*>", RegexOptions.IgnoreCase)]
    private static partial Regex Head();

    #endregion

    #region 模型

    /// <summary>送出去的檔：樣品拆開之後的一個檔怎麼回給瀏覽器，資料庫裡沒有這一種列</summary>
    public class Piece
    {
        /// <summary>狀態：200 是有這個檔，404 是沒有</summary>
        public int status { get; set; } = 200;

        /// <summary>內容種類：瀏覽器照它顯示</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>內容：這個檔的位元組</summary>
        public byte[] body { get; set; } = [];
    }

    #endregion
}

using System.ComponentModel.DataAnnotations;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.Extensions.Caching.Memory;
using Models.Service;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>Design：客戶用網址看給過的樣品、說哪裡要改、確認；公司的人用案件看同一頁，回覆、標改好了</summary>
/// <remarks>誰在看由 vw_design 的 seat 認：客戶是網址裡的代號，公司的人是案件的編號（進得了案件那一頁的人）。
/// 每一件事是 design 的一列；客戶寫的、確認的，在跟開發的對話（pm 的 chat）也接一則。樣品的檔照版本拆一次，十分鐘沒有人看就放掉。</remarks>
public partial class DesignLogic(DesignStore store, PmStore pm, IMemoryCache cache)
{
    /// <summary>還能確認、取消確認的階段：報價之前</summary>
    private static readonly string[] Before = ["ready", "sample", "agreed"];

    /// <summary>附的檔合計最多多少</summary>
    private const int Heavy = 20 * 1024 * 1024;

    #region 打開

    /// <summary>打開：客戶打開記一次；公司的人拿到中間那一格用的代號。網址不能用、還沒有樣品是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public Page? Open(Sent sent, string staffNo)
    {
        // 誰在看；看得到的版本一個都沒有就打不開
        var seat = Sit(sent, staffNo);
        var row = new[] { seat }.OfType<Seat>().Where(one => one.versions.Count > 0).Select(one => pm.QueryPmItem("case", one.id.ToString())).FirstOrDefault();

        if (seat == null || row == null)
        {
            return null;
        }

        // 記一列：客戶打開了一次，或公司的人這一次用的代號
        var pass = Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(16));
        store.InsertDesignList([seat.staff
            ? new design { type = "pass", request_id = seat.id, actor_no = staffNo, key = pass }
            : new design { type = "open", request_id = seat.id }]);

        return new Page
        {
            key = seat.staff ? "" : sent.key!,
            case_id = seat.staff ? seat.id.ToString() : "",
            pass = seat.staff ? pass : sent.key!,
            at = string.Concat(sent.v),
            name = string.Concat(row.subject),
            staff = seat.staff,
            who = seat.staff ? "" : string.Concat(row.contact),
        };
    }

    /// <summary>版本和確認：看得到的每一版、每一頁跟上一版比、確認到哪裡了；網址不能用是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="file">留言和樣品的檔從哪裡下載：那一支的網址</param>
    public Top? OpenTop(Sent sent, string staffNo, string file)
    {
        var seat = Sit(sent, staffNo);

        if (seat == null || seat.versions.Count == 0)
        {
            return null;
        }

        // 這個案件走到哪一步、確認到第幾版、最新一版客戶看過哪幾頁
        var row = pm.QueryPmItem("case", seat.id.ToString());
        var book = store.QueryDesignItem("book", seat.id.ToString());
        var seen = store.QueryDesignItems("see", seat.id).Select(one => one.page + one.sign).ToHashSet();
        var books = seat.versions.Select(Bundle).ToList();
        var newest = seat.versions[0].version.GetValueOrDefault();
        var open = !seat.staff && Before.Contains(row?.stage);

        return new Top
        {
            now = newest,
            versions = [.. seat.versions.Select((one, at) =>
            {
                // 上一版每一頁的指紋；第一版沒有得比
                var old = books.Skip(at + 1).Select(two => two.pages.ToDictionary(page => page.file, page => page.sign)).FirstOrDefault();
                var links = Read<string>(one.links);
                var files = Read<Kept>(one.files);

                return new Version
                {
                    no = one.version.GetValueOrDefault(),
                    at = string.Concat(one.at_text),
                    name = string.Concat(one.name),
                    kind = books[at].pages.Count > 0 ? "page" : links.Count > 0 ? "link" : "file",
                    href = links.Concat(files.Select(two => Address(file, two.id, sent))).FirstOrDefault(""),
                    pages = JsonSerializer.Serialize(books[at].pages.Select(page => new Marked
                    {
                        file = page.file,
                        name = page.name,
                        mark = old == null || old.GetValueOrDefault(page.file) == page.sign ? "" : old.ContainsKey(page.file) ? "有改" : "新的",
                    })),
                };
            })],
            unseen = string.Join("、", books[0].pages.Where(page => !seen.Contains(page.file + page.sign)).Select(page => page.name)),
            agreed = string.Concat(book?.version),
            agree_text = string.Concat(book?.agreed_text),
            can_agree = open && book?.version != newest,
            can_cancel = open && book?.version == newest,
        };
    }

    /// <summary>每一則留言和它的回覆，舊的在前；網址不能用是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="file">留言的檔從哪裡下載：那一支的網址</param>
    public Notes? OpenNotes(Sent sent, string staffNo, string file)
    {
        var seat = Sit(sent, staffNo);

        if (seat == null)
        {
            return null;
        }

        // 留言、回覆；刪掉的不列
        var notes = store.QueryDesignItems("note", seat.id).Where(one => one.gone != true).ToList();
        var replies = store.QueryDesignItems("reply", seat.id).Where(one => one.gone != true).ToLookup(one => one.note_id);

        // 圖片、其他檔帶上下載的網址
        List<Kept> Held(string? files) => [.. Read<Kept>(files).Select(one => new Kept { id = one.id, name = one.name, size = one.size, href = Address(file, one.id, sent) })];

        var rows = notes.Select(one => new Note
        {
            id = long.Parse(one.id!),
            no = one.no.GetValueOrDefault(),
            v = one.version.GetValueOrDefault(),
            state = one.done > 0 ? "done" : "open",
            page = string.Concat(one.page),
            screen = string.Concat(one.screen),
            spot = string.Concat(one.spot),
            x = string.Concat(one.x),
            y = string.Concat(one.y),
            who = string.Concat(one.who),
            at = string.Concat(one.at_text),
            text = string.Concat(one.body),
            place = string.Join("，", new[] { Spot(seat, one.version.GetValueOrDefault(), string.Concat(one.page), string.Concat(one.screen)), $"第 {one.version} 版", one.edited == true ? "改過" : "" }.Where(two => two != "")),
            pictures = Held(one.pictures),
            files = Held(one.files),
            mine = seat.Wrote(one),
            can_done = seat.staff && one.done == 0,
            can_undone = seat.staff && one.done > 0,
            done_text = one.done > 0 ? $"第 {one.done} 版改好了" : "",
            replies = [.. replies[one.id].Select(two => new Reply
            {
                id = long.Parse(two.id!),
                who = string.Concat(two.who),
                at = string.Concat(two.at_text),
                text = string.Concat(two.body),
                pictures = Held(two.pictures),
                files = Held(two.files),
                mine = seat.Wrote(two),
            })],
        }).ToList();

        return new Notes
        {
            rows = rows,
            open = rows.Count(one => one.state == "open"),
            done = rows.Count(one => one.state == "done"),
            empty_open = rows.Count == 0 ? "還沒有留言" : "都改好了",
        };
    }

    /// <summary>樣品裡的一個檔：網頁放進中間那一格用的程式、網址換成這一版自己的；圖片當一頁看時包成一頁；客戶看到的頁記下來</summary>
    /// <param name="code">誰在看：客戶的網址代號，或公司的人這一次的代號</param>
    /// <param name="no">第幾版</param>
    /// <param name="path">樣品裡的路徑</param>
    /// <param name="page">是不是當一頁看</param>
    /// <param name="root">樣品的檔從哪裡拿：那一支的網址</param>
    public Piece OpenSite(string code, int no, string path, bool page, string root)
    {
        // 這個代號對到的案件、它看得到的那一版
        var held = store.QueryDesignItem("seat", code);
        var version = new[] { held }.OfType<vw_design>().SelectMany(one => Versions(one.case_id.GetValueOrDefault(), one.us == true)).FirstOrDefault(one => one.version == no);
        var book = version == null ? new DesignBundle.Book() : Bundle(version);

        // 哪一個檔、它是哪一頁
        var asked = book.pages.FirstOrDefault(one => one.file == path);
        var file = DesignBundle.Find(book.files, asked?.path ?? path);
        var sheet = file == null ? null : book.pages.FirstOrDefault(one => one.path == file.path);
        var start = $"{root}/{code}/{no}/";

        // 客戶第一次看到這一頁現在的內容：記下來
        store.InsertDesignList([.. new[] { sheet }.OfType<DesignBundle.Page>()
            .Where(one => held!.us != true && !store.QueryDesignItems("see", held.case_id!.Value).Any(two => two.page == Cut(one.file, 400) && two.sign == one.sign))
            .Select(one => new design { type = "see", request_id = held!.case_id!.Value, page = Cut(one.file, 400), sign = one.sign })]);

        // 一頁：最前面放中間那一格用的程式，「/」開頭的網址換成這一版自己的
        Piece Html(int status, string name, string text)
        {
            var script = $"<script data-base=\"{start}\" data-page=\"{Uri.EscapeDataString(name)}\">{store.QueryFrameScript()}</script>";
            var own = Rooted().Replace(text.TrimStart('\uFEFF'), one => $"{one.Groups[1].Value}=\"{start}");
            var head = Head().Match(own);

            return new Piece { status = status, type = "text/html; charset=utf-8", body = Encoding.UTF8.GetBytes(head.Success ? own.Insert(head.Index + head.Length, script) : script + own) };
        }

        return (file, sheet) switch
        {
            ({ } one, _) when DesignBundle.IsHtml(one.path) => Html(200, sheet!.file, Encoding.UTF8.GetString(one.body)),
            ({ } one, { } two) when page => Html(200, two.file, Plain($"<img alt=\"\" src=\"{Uri.EscapeDataString(one.path.Split('/')[^1])}\">")),
            ({ } one, _) when DesignBundle.Extension(one.path) == ".css" => new Piece { type = DesignBundle.TypeOf(one.path), body = Encoding.UTF8.GetBytes(Inside().Replace(Encoding.UTF8.GetString(one.body), two => $"url({two.Groups[1].Value}{start}")) },
            ({ } one, _) => new Piece { type = DesignBundle.TypeOf(one.path), body = one.body },
            _ when DesignBundle.Extension(path) is not ("" or ".html" or ".htm") => new Piece { status = 404, type = "text/plain; charset=utf-8" },
            _ => Html(404, "", Plain("<p>樣品裡還沒有這一頁</p>")),
        };
    }

    /// <summary>下載一個檔：留言附的，（編號前面有 note-），或樣品裡不是網頁、圖片的；看不到那個案件、那一版的是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="id">那個檔的編號</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PmLogic.Upload? File(Sent sent, string id, string staffNo)
    {
        var seat = Sit(sent, staffNo);

        // 樣品的檔要在看得到的版本裡；留言的檔要是這個案件的
        var sample = seat != null && seat.versions.SelectMany(one => Read<Kept>(one.files)).Any(one => one.id == id) ? pm.QueryPmItem("sample_put", id) : null;
        var note = seat != null && id.StartsWith("note-", StringComparison.Ordinal) ? store.QueryDesignItem("file", id["note-".Length..]) : null;

        return new[]
            {
                sample == null ? null : new PmLogic.Upload { name = string.Concat(sample.name), type = string.Concat(sample.content_type), content = sample.content ?? [] },
                note == null || note.case_id != seat!.id ? null : new PmLogic.Upload { name = string.Concat(note.name), type = string.Concat(note.content_type), content = note.content ?? [] },
            }
            .FirstOrDefault(one => one != null);
    }

    #endregion

    #region 留言、確認

    /// <summary>寫一則留言、回覆一則、修改自己寫的；客戶寫的在跟開發的對話也接一則</summary>
    /// <param name="sent">誰在看哪一個案件、寫什麼、寫在哪裡</param>
    /// <param name="files">附的檔</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PageData.Answer Write(Sent sent, IReadOnlyList<PmLogic.Upload> files, string staffNo)
    {
        // 誰寫的、寫什麼；回覆、修改的是哪一則
        var seat = Sit(sent, staffNo);
        var text = (sent.text ?? "").Trim();
        var who = Cut((sent.who ?? "").Trim(), 100);
        var id = string.Concat(sent.id);
        var found = seat == null || sent.type == "new" ? null : Find(seat, id);

        // 寫不成的原因
        var reasons = new[]
        {
            (when: seat == null, text: "這個網址不能用了，請跟給你網址的人要新的"),
            (when: seat is { staff: false } && who == "", text: "要填名字"),
            (when: text == "" && files.Count == 0, text: "要寫字或加檔案"),
            (when: text.Length > 2000, text: "最多 2000 個字"),
            (when: files.Sum(one => (long)one.content.Length) > Heavy, text: "檔案合計最多 20MB"),
            (when: seat != null && sent.type is not ("new" or "reply" or "edit"), text: "沒有這個動作"),
            (when: seat != null && sent.type is "reply" or "edit" && found == null, text: "這一則已經刪除"),
            (when: found != null && sent.type == "edit" && !seat!.Wrote(found), text: "只能修改自己寫的"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫這一則：新的留言記下第幾版、哪一頁、哪一張、指著哪裡；看不到那一版時是最新的
        var fresh = sent.type == "new";
        var version = seat!.versions.Select(one => one.version).Where(one => one == sent.v).Concat(seat.versions.Select(one => one.version)).FirstOrDefault();
        var row = new design
        {
            type = new Dictionary<string, string> { ["new"] = "note", ["reply"] = "reply", ["edit"] = "edit" }[sent.type!],
            request_id = seat.id,
            parent_id = sent.type == "reply" ? long.Parse(found!.note_id!) : sent.type == "edit" ? long.Parse(found!.id!) : null,
            version = fresh ? version : null,
            actor_no = seat.staff ? staffNo : null,
            guest = seat.staff ? null : seat.me,
            name = seat.staff ? null : who,
            body = text,
            page = fresh ? Cut(sent.page ?? "", 400) : null,
            screen = fresh ? Cut(sent.screen ?? "", 200) : null,
            spot = fresh ? new[] { sent.spot ?? "" }.Where(one => one.Length <= 2000).FirstOrDefault("") : null,
            x = fresh ? Number(sent.x) : null,
            y = fresh ? Number(sent.y) : null,
        };
        store.InsertDesignList([row]);

        // 附的檔
        store.InsertDesignList([.. files.Where(_ => sent.type != "edit").Select(one => new design
        {
            type = "file",
            request_id = seat.id,
            parent_id = row.id,
            actor_no = row.actor_no,
            name = Cut(one.name, 255),
            content_type = Cut(one.type, 100),
            size = one.content.Length,
            content = one.content,
        })]);

        // 客戶寫的在跟開發的對話接一則：這裡寫在哪一版、哪裡，他寫的字照 design 現在的
        var place = fresh ? Spot(seat, version.GetValueOrDefault(), row.page!, row.screen!) : "";
        pm.InsertPmList([.. new[] { seat }.Where(one => !one.staff && sent.type != "edit").Select(_ => new pm
        {
            type = "chat",
            request_id = seat.id,
            name = who,
            design_id = row.id,
            body = fresh ? $"在樣品第 {version} 版留言{(place == "" ? "" : $"（{place}）")}：" : $"在樣品回覆留言 {Thread(seat, found!.note_id!)?.no}：",
        })]);

        return PageData.Answer.Success("已送出", seat.id.ToString());
    }

    /// <summary>刪除自己寫的一則，或復原</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="type">drop 是刪除，back 是復原</param>
    public PageData.Answer Drop(Sent sent, string staffNo, string type)
    {
        // 那一則；刪掉了的也找得到，才復原得了
        var seat = Sit(sent, staffNo);
        var found = seat == null ? null : store.QueryDesignItems("note", seat.id).Concat(store.QueryDesignItems("reply", seat.id)).FirstOrDefault(one => one.id == sent.id.ToString());

        var reasons = new[]
        {
            (when: found == null, text: "找不到這一則"),
            (when: found != null && !seat!.Wrote(found), text: "只能刪除自己寫的"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        store.InsertDesignList([new design { type = type, request_id = seat!.id, parent_id = long.Parse(found!.id!), actor_no = seat.staff ? staffNo : null }]);

        return PageData.Answer.Success(type == "drop" ? "已刪除" : "已復原", seat.id.ToString());
    }

    /// <summary>公司的人標改好了（寫在現在最新的那一版），或標回還沒改好</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則、標成哪一種</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PageData.Answer Done(Sent sent, string staffNo)
    {
        var seat = Sit(sent, staffNo);
        var found = seat is { staff: true } ? Thread(seat, string.Concat(sent.id)) : null;

        if (found == null)
        {
            return PageData.Answer.Error("找不到這一則");
        }

        store.InsertDesignList([new design { type = sent.on == 1 ? "done" : "undone", request_id = seat!.id, parent_id = long.Parse(found.id!), actor_no = staffNo, version = seat.versions.Select(one => one.version).FirstOrDefault() }]);

        return PageData.Answer.Success("已記下", seat.id.ToString());
    }

    /// <summary>客戶確認現在這一版，或取消確認；在跟開發的對話也接一則</summary>
    /// <param name="sent">誰在看哪一個案件、確認第幾版、誰確認的</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PageData.Answer Agree(Sent sent, string staffNo)
    {
        // 這個案件走到哪一步、現在確認到第幾版
        var seat = Sit(sent, staffNo);
        var row = seat == null ? null : pm.QueryPmItem("case", seat.id.ToString());
        var book = seat == null ? null : store.QueryDesignItem("book", seat.id.ToString());
        var on = sent.on == 1;
        var who = Cut((sent.who ?? "").Trim(), 100);

        // 記不成的原因
        var reasons = new[]
        {
            (when: seat == null || seat.staff, text: "這個網址不能用了，請跟給你網址的人要新的"),
            (when: row != null && on && who == "", text: "要填名字"),
            (when: row != null && !Before.Contains(row.stage), text: "已經報價了，要改請跟給你網址的人說"),
            (when: row != null && on && sent.v != row.version, text: "剛剛給了新的一版，看過再確認"),
            (when: row != null && !on && book?.version == null, text: "還沒有確認過"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 記下來，跟開發的對話接一則
        var made = new design { type = on ? "agree" : "cancel", request_id = seat!.id, version = on ? sent.v : book!.version, name = on ? who : book!.who };
        store.InsertDesignList([made]);
        pm.InsertPmList([new pm { type = "chat", request_id = seat.id, name = made.name, design_id = made.id, body = on ? $"確認了樣品第 {made.version} 版" : "取消確認樣品" }]);

        return PageData.Answer.Success("已記下", seat.id.ToString());
    }

    #endregion

    #region 機械動作

    /// <summary>誰在看哪一個案件：有網址代號的是客戶，有案件編號的是公司的人；都對不到是空的</summary>
    /// <param name="sent">送來的代號、案件編號</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    private Seat? Sit(Sent sent, string staffNo)
    {
        // 客戶的代號只認給客戶的那一種；案件編號只有公司的人能用
        var guest = string.IsNullOrEmpty(sent.key) ? null : store.QueryDesignItem("seat", sent.key);
        var id = string.IsNullOrEmpty(sent.key) && staffNo != "" ? sent.@case.GetValueOrDefault() : guest is { us: false } ? guest.case_id.GetValueOrDefault() : 0;
        var staff = guest == null;

        return id == 0 ? null : new Seat { id = id, staff = staff, me = staff ? staffNo : Cut(sent.me ?? "", 64), versions = Versions(id, staff) };
    }

    /// <summary>看得到的版本，新的在前：客戶只看得到給過的</summary>
    /// <param name="id">哪一個案件</param>
    /// <param name="staff">是不是公司的人</param>
    private List<vw_pm> Versions(int id, bool staff) =>
        [.. pm.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), how = "is", value = "version" }, new PageQuery.Term { field = nameof(vw_pm.case_id), how = "is", value = id.ToString() }],
            sort = nameof(vw_pm.version),
            desc = true,
            take = 1000,
        }).rows.Where(one => staff || one.given == true)];

    /// <summary>一版樣品拆開後的樣子：同一版只拆一次，十分鐘沒有人看就放掉</summary>
    /// <param name="version">哪一版</param>
    private DesignBundle.Book Bundle(vw_pm version) =>
        cache.GetOrCreate("design-" + version.id, entry =>
        {
            entry.SlidingExpiration = TimeSpan.FromMinutes(10);

            return DesignBundle.Open(Read<Kept>(version.files).Select(one => pm.QueryPmItem("sample_put", one.id)).OfType<vw_pm>()
                .Select(one => new PmLogic.Upload { name = string.Concat(one.name), content = one.content ?? [] }));
        })!;

    /// <summary>一則留言寫在哪裡：很多頁的先寫頁的名稱，再寫那一張畫面</summary>
    /// <param name="seat">誰在看哪一個案件</param>
    /// <param name="no">第幾版</param>
    /// <param name="page">哪一頁</param>
    /// <param name="screen">哪一張畫面</param>
    private string Spot(Seat seat, int no, string page, string screen)
    {
        var pages = seat.versions.Where(one => one.version == no).Select(one => Bundle(one).pages).FirstOrDefault([]);

        return string.Join("，", new[] { pages.Where(one => pages.Count > 1 && one.file == page).Select(one => one.name).FirstOrDefault(""), screen }.Where(one => one != ""));
    }

    /// <summary>一則留言；刪掉了、沒有是空的</summary>
    /// <param name="seat">誰在看哪一個案件</param>
    /// <param name="id">留言的編號</param>
    private vw_design? Thread(Seat seat, string id) =>
        store.QueryDesignItems("note", seat.id).FirstOrDefault(one => one.id == id && one.gone != true);

    /// <summary>一則留言或回覆；刪掉了、沒有是空的</summary>
    /// <param name="seat">誰在看哪一個案件</param>
    /// <param name="id">留言或回覆的編號</param>
    private vw_design? Find(Seat seat, string id) =>
        Thread(seat, id) ?? store.QueryDesignItems("reply", seat.id).FirstOrDefault(one => one.id == id && one.gone != true);

    /// <summary>下載一個檔的網址：帶著誰在看</summary>
    /// <param name="file">那一支的網址</param>
    /// <param name="id">那個檔的編號</param>
    /// <param name="sent">誰在看哪一個案件</param>
    private static string Address(string file, string id, Sent sent) =>
        $"{file}/{id}?key={Uri.EscapeDataString(sent.key ?? "")}&case={sent.@case}";

    /// <summary>JSON 陣列的文字讀成清單；空的是零筆</summary>
    /// <param name="text">那一欄的值</param>
    private static List<T> Read<T>(string? text) =>
        JsonSerializer.Deserialize<List<T>>(text ?? "[]")!;

    /// <summary>一段字最多留幾個字</summary>
    /// <param name="text">字</param>
    /// <param name="length">最多幾個</param>
    private static string Cut(string text, int length) =>
        text[..Math.Min(text.Length, length)];

    /// <summary>位置的數字；沒有指出位置、不是數字是空的</summary>
    /// <param name="text">送來的字</param>
    private static decimal? Number(string? text) =>
        decimal.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out var number) && Math.Abs(number) < 100000 ? Math.Round(number, 6) : null;

    /// <summary>只有一樣東西的一頁</summary>
    /// <param name="body">那樣東西</param>
    private static string Plain(string body) =>
        "<!DOCTYPE html><html lang=\"zh-Hant\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><style>body{margin:0;font:14px/1.6 system-ui,sans-serif}img{display:block;max-width:100%;margin:auto}p{margin:0;padding:3rem 1rem;text-align:center;color:#62666a}</style></head><body>" + body + "</body></html>";

    [GeneratedRegex("\\b(src|href|action)=\"/(?!/)", RegexOptions.IgnoreCase)]
    private static partial Regex Rooted();

    [GeneratedRegex("url\\((['\"]?)/(?!/)", RegexOptions.IgnoreCase)]
    private static partial Regex Inside();

    [GeneratedRegex("<head[^>]*>", RegexOptions.IgnoreCase)]
    private static partial Regex Head();

    #endregion

    #region 模型

    /// <summary>送來的：每一支都帶誰在看哪一個案件，其他照做的事</summary>
    public class Sent
    {
        /// <summary>客戶的網址代號；公司的人是空的</summary>
        [StringLength(64)]
        public string? key { get; set; }

        /// <summary>公司的人看哪一個案件；客戶是空的</summary>
        public int? @case { get; set; }

        /// <summary>客戶那台瀏覽器的代號</summary>
        [StringLength(64)]
        public string? me { get; set; }

        /// <summary>第幾版</summary>
        public int? v { get; set; }

        /// <summary>寫哪一種：new 新的留言、reply 回覆、edit 修改</summary>
        [StringLength(10)]
        public string? type { get; set; }

        /// <summary>哪一則留言或回覆</summary>
        public long id { get; set; }

        /// <summary>客戶填的名字</summary>
        [StringLength(30)]
        public string? who { get; set; }

        /// <summary>寫的字</summary>
        public string? text { get; set; }

        /// <summary>哪一頁</summary>
        public string? page { get; set; }

        /// <summary>哪一張畫面；整頁是空的</summary>
        public string? screen { get; set; }

        /// <summary>指著哪一個東西；沒有指出位置是空的</summary>
        public string? spot { get; set; }

        /// <summary>指的位置，橫向</summary>
        public string? x { get; set; }

        /// <summary>指的位置，直向</summary>
        public string? y { get; set; }

        /// <summary>1 是改好了、確認；0 是還沒改好、取消確認</summary>
        public int on { get; set; }
    }

    /// <summary>誰在看哪一個案件</summary>
    private class Seat
    {
        /// <summary>案件的編號</summary>
        public int id { get; set; }

        /// <summary>是不是公司的人</summary>
        public bool staff { get; set; }

        /// <summary>公司的人的 AD，或客戶那台瀏覽器的代號</summary>
        public string me { get; set; } = string.Empty;

        /// <summary>看得到的版本，新的在前</summary>
        public List<vw_pm> versions { get; set; } = [];

        /// <summary>這一則是不是他寫的</summary>
        /// <param name="row">留言或回覆</param>
        public bool Wrote(vw_design row) =>
            me != "" && (staff ? row.actor_no : row.guest) == me;
    }

    /// <summary>那一頁的外框要的</summary>
    public class Page
    {
        /// <summary>客戶的網址代號；公司的人是空字串</summary>
        public string key { get; set; } = string.Empty;

        /// <summary>公司的人看的那個案件；客戶是空字串</summary>
        public string case_id { get; set; } = string.Empty;

        /// <summary>中間那一格拿樣品的檔用的代號</summary>
        public string pass { get; set; } = string.Empty;

        /// <summary>一打開看第幾版；空的是最新的</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>案件的項目名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>是不是公司的人</summary>
        public bool staff { get; set; }

        /// <summary>名字先填好的：這個案件的聯絡人</summary>
        public string who { get; set; } = string.Empty;
    }

    /// <summary>版本和確認</summary>
    public class Top
    {
        /// <summary>最新的是第幾版</summary>
        public int now { get; set; }

        /// <summary>看得到的每一版，新的在前</summary>
        public List<Version> versions { get; set; } = [];

        /// <summary>最新的那一版客戶還沒看過的頁，用頓號隔開</summary>
        public string unseen { get; set; } = string.Empty;

        /// <summary>確認到第幾版；沒有是空字串</summary>
        public string agreed { get; set; } = string.Empty;

        /// <summary>誰在什麼時候確認了哪一版；沒有是空字串</summary>
        public string agree_text { get; set; } = string.Empty;

        /// <summary>能不能確認</summary>
        public bool can_agree { get; set; }

        /// <summary>能不能取消確認</summary>
        public bool can_cancel { get; set; }
    }

    /// <summary>一版</summary>
    public class Version
    {
        /// <summary>第幾版</summary>
        public int no { get; set; }

        /// <summary>什麼時候放上來的</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>檔名、網址</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>怎麼看：page 放在中間那一格、link 另開分頁、file 下載</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>那個網址，或檔案的網址</summary>
        public string href { get; set; } = string.Empty;

        /// <summary>每一頁，JSON：檔、名稱、跟上一版比</summary>
        public string pages { get; set; } = string.Empty;
    }

    /// <summary>一頁跟上一版比</summary>
    public class Marked
    {
        /// <summary>哪一頁</summary>
        public string file { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>有改、新的；一樣的是空字串</summary>
        public string mark { get; set; } = string.Empty;
    }

    /// <summary>每一則留言</summary>
    public class Notes
    {
        /// <summary>每一則，舊的在前</summary>
        public List<Note> rows { get; set; } = [];

        /// <summary>還沒改好的幾則</summary>
        public int open { get; set; }

        /// <summary>改好了的幾則</summary>
        public int done { get; set; }

        /// <summary>沒有還沒改好的時寫的那一行</summary>
        public string empty_open { get; set; } = string.Empty;
    }

    /// <summary>一則回覆；留言也有這些</summary>
    public class Reply
    {
        /// <summary>編號</summary>
        public long id { get; set; }

        /// <summary>誰寫的</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>什麼時候</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>寫的字</summary>
        public string text { get; set; } = string.Empty;

        /// <summary>附的圖片</summary>
        public List<Kept> pictures { get; set; } = [];

        /// <summary>附的其他檔</summary>
        public List<Kept> files { get; set; } = [];

        /// <summary>是不是自己寫的</summary>
        public bool mine { get; set; }
    }

    /// <summary>一則留言</summary>
    public class Note : Reply
    {
        /// <summary>號碼</summary>
        public int no { get; set; }

        /// <summary>寫在第幾版</summary>
        public int v { get; set; }

        /// <summary>open 還沒改好、done 改好了</summary>
        public string state { get; set; } = string.Empty;

        /// <summary>哪一頁</summary>
        public string page { get; set; } = string.Empty;

        /// <summary>哪一張畫面</summary>
        public string screen { get; set; } = string.Empty;

        /// <summary>指著哪一個東西</summary>
        public string spot { get; set; } = string.Empty;

        /// <summary>指的位置，橫向</summary>
        public string x { get; set; } = string.Empty;

        /// <summary>指的位置，直向</summary>
        public string y { get; set; } = string.Empty;

        /// <summary>寫在哪裡寫成的字</summary>
        public string place { get; set; } = string.Empty;

        /// <summary>能不能標改好了</summary>
        public bool can_done { get; set; }

        /// <summary>能不能標回還沒改好</summary>
        public bool can_undone { get; set; }

        /// <summary>第幾版改好了；還沒改好是空字串</summary>
        public string done_text { get; set; } = string.Empty;

        /// <summary>每一則回覆，舊的在前</summary>
        public List<Reply> replies { get; set; } = [];
    }

    /// <summary>一個檔</summary>
    public class Kept
    {
        /// <summary>下載用的編號；留言的前面有 note-</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>檔名</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>大小寫成的字</summary>
        public string size { get; set; } = string.Empty;

        /// <summary>下載的網址</summary>
        public string href { get; set; } = string.Empty;
    }

    /// <summary>樣品裡的一個檔送出去的樣子</summary>
    public class Piece
    {
        /// <summary>狀態碼</summary>
        public int status { get; set; } = 200;

        /// <summary>內容的種類</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>內容</summary>
        public byte[] body { get; set; } = [];
    }

    #endregion
}

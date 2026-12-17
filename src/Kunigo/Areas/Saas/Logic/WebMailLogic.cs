using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using Models.Mail;
using Models.Person;
using Npgsql;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>WebMail：公司人員在站台上收、寄自己公司信箱的信</summary>
/// <remarks>每個人只看得到自己的信：資料庫的 Row-Level Security 照登入的人擋，這裡再只認 vw_mail 的 type 是 sent（自己寄的）、received（收到的）、draft（草稿）的信。
/// 信由 Kunigo.MailJob 寄；這裡只寫發生的事：一封要寄的信、看過了、標成未讀取、搬到哪一個信件匣、旗標、分類、草稿、附件、資料夾、簽名、規則。
/// 狀態、在哪一個信件匣、未讀幾封、分段、時間的寫法、內文的開頭、回覆和轉寄時的收件人和主旨、規則的字都是資料庫算的；收到的信照規則做也是資料庫做的。</remarks>
public partial class WebMailLogic(MailStore store, OrgStore org)
{
    /// <summary>簽名在 vw_mail 的 type</summary>
    private const string Sign = "signature";

    /// <summary>收信規則在 vw_mail 的 type</summary>
    private const string Rule = "rule";

    /// <summary>往來過的信箱在 vw_mail 的 type</summary>
    private const string Contact = "contact";

    /// <summary>編輯框裡的一行空行：新開的草稿內文先空一行再接簽名，寄出的信內文和原信之間也空一行</summary>
    private const string Blank = "<div><br></div>";

    /// <summary>規則的條件最多幾個字</summary>
    private const int RuleMost = 200;

    /// <summary>資料庫的限制擋下來時給使用者看的字：限制的名字對到字</summary>
    private static readonly Dictionary<string, string> Checks = new()
    {
        ["mail_rule_when"] = "至少填一個條件", ["mail_rule_then"] = "至少勾一個動作", ["mail_rule_long"] = "每個條件最多 200 個字", ["mail_rule_box"] = "要選資料夾", ["mail_rule_tag"] = "要選分類",
        ["mail_signature_long"] = "簽名最多 1,000 個字", ["mail_signature"] = "簽名已經被改過，重新打開設定再存一次",
    };

    /// <summary>「未讀取」和「篩選」的每一項：代號對到清單多加的條件</summary>
    private static readonly Dictionary<string, PageQuery.Term> Picks = new()
    {
        ["unread"] = new() { field = nameof(vw_mail.state), value = "unread" },
        ["flag"] = new() { field = nameof(vw_mail.flag), value = "flag" },
        ["file"] = new() { field = nameof(vw_mail.file_count), how = "min", value = "1" },
        ["red"] = new() { field = nameof(vw_mail.tag), how = "has", value = "red" },
        ["orange"] = new() { field = nameof(vw_mail.tag), how = "has", value = "orange" },
        ["yellow"] = new() { field = nameof(vw_mail.tag), how = "has", value = "yellow" },
        ["green"] = new() { field = nameof(vw_mail.tag), how = "has", value = "green" },
        ["blue"] = new() { field = nameof(vw_mail.tag), how = "has", value = "blue" },
        ["purple"] = new() { field = nameof(vw_mail.tag), how = "has", value = "purple" },
    };

    /// <summary>收到的信在 vw_mail 的 type</summary>
    private const string Inbox = "received";

    /// <summary>自己寄的信在 vw_mail 的 type</summary>
    private const string Outbox = "sent";

    /// <summary>草稿在 vw_mail 的 type</summary>
    private const string Draft = "draft";

    /// <summary>附件在 vw_mail 的 type</summary>
    private const string Paper = "file";

    /// <summary>信件匣在 vw_mail 的 type</summary>
    private const string Place = "box";

    /// <summary>清單一次拿幾封；捲到最下面再拿下一段</summary>
    private const int Most = 100;

    /// <summary>主旨最多幾個字</summary>
    private const int SubjectMost = 200;

    /// <summary>資料夾的名稱最多幾個字</summary>
    private const int NameMost = 50;

    /// <summary>一封信的附件合計最多幾個位元組（20MB）</summary>
    private const int FilesMost = 20 * 1024 * 1024;

    /// <summary>狀態是紅字的：被拒、不確定</summary>
    private static readonly Dictionary<string, string> Looks = new() { ["rejected"] = "sp-warn", ["uncertain"] = "sp-warn" };

    /// <summary>固定的信件匣的圖示；不在這裡的是自己開的資料夾</summary>
    private static readonly Dictionary<string, string> Icons = new()
    {
        ["inbox"] = "inbox", ["drafts"] = "pencil-line", ["sent"] = "send", ["deleted"] = "trash-2", ["junk"] = "shield-alert",
    };

    /// <summary>固定的信件匣一封也沒有時寫的字</summary>
    private static readonly Dictionary<string, string> Blanks = new()
    {
        ["inbox"] = "收件匣沒有信", ["drafts"] = "沒有草稿", ["sent"] = "還沒有寄出的信", ["deleted"] = "沒有刪除的信", ["junk"] = "沒有垃圾郵件",
    };

    /// <summary>信可以搬去的固定的信件匣；gone 是永久刪除</summary>
    private static readonly string[] Places = ["inbox", "sent", "deleted", "junk", "gone"];

    /// <summary>分類：代號和畫面上的名稱</summary>
    private static readonly Dictionary<string, string> Tags = new()
    {
        ["red"] = "紅色類別", ["orange"] = "橘色類別", ["yellow"] = "黃色類別", ["green"] = "綠色類別", ["blue"] = "藍色類別", ["purple"] = "紫色類別",
    };

    /// <summary>照什麼排：代號對到 vw_mail 的欄；不在這裡的照日期</summary>
    private static readonly Dictionary<string, string> Sorts = new() { ["who"] = nameof(vw_mail.who_text), ["subject"] = nameof(vw_mail.subject) };

    /// <summary>對一封信記一筆的事：標成已讀取、未讀取，加上和拿掉旗標，加上和拿掉一種分類</summary>
    private static readonly string[] Marks = ["read", "unread", "flag", "unflag", "tag", "untag"];

    /// <summary>收件者、副本、密件副本裡一個一個信箱之間的分隔：逗號、分號、空白</summary>
    [GeneratedRegex(@"[,，;；\s]+")]
    private static partial Regex Between();

    /// <summary>一個信箱的樣子</summary>
    [GeneratedRegex(@"^[^\s@]+@[^\s@]+\.[^\s@]+$")]
    private static partial Regex Address();

    /// <summary>內文（html）裡看不到的部分：標籤、不換行的空白、空白；拿掉之後還有字，內文才有寫字</summary>
    [GeneratedRegex(@"<[^>]*>|&nbsp;|\s", RegexOptions.IgnoreCase)]
    private static partial Regex Unseen();

    /// <summary>內文（html）裡的一張圖</summary>
    [GeneratedRegex(@"<img\b", RegexOptions.IgnoreCase)]
    private static partial Regex Picture();

    #region 讀

    /// <summary>左邊那一欄：自己的公司信箱、固定的信件匣和自己開的資料夾各自一份、每一個右邊的數字、現在看哪一個、哪幾個子資料夾收起來</summary>
    /// <param name="box">現在看哪一個信件匣的代號</param>
    /// <param name="shut">收起來的資料夾的編號，用空白隔開</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public Boxes OpenBoxes(string? box, string? shut, string mailbox)
    {
        // 每一個信件匣：固定的和自己開的資料夾分開；收起來的資料夾底下的不列
        var all = Rows(box, shut);
        var rows = all.Where(one => !one.own).ToList();
        var folders = all.Where(one => one.own && !one.hidden).ToList();

        return all.Where(one => one.active != string.Empty)
            .Select(now => new Boxes { mailbox = mailbox, box = now.code, name = now.name, icon = now.icon, count = now.count, rows = rows, folders = folders })
            .DefaultIfEmpty(new Boxes { mailbox = mailbox, rows = rows, folders = folders }).First();
    }

    /// <summary>收件匣幾封未讀，功能選單上 WebMail 右邊寫的數字；沒有未讀是空字串</summary>
    public string OpenUnread() =>
        string.Concat(store.QueryMailItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_mail.type), Place), Is(nameof(vw_mail.box), "inbox")],
            sort = nameof(vw_mail.position),
            take = 1,
        }).rows.Select(row => row.count_text).FirstOrDefault());

    /// <summary>中間的清單的一段：一個信件匣（或所有信件匣）裡對得上搜尋和篩選的信，照指定的欄排；照日期排時分段（今天、昨天、本週、上週、更早）</summary>
    /// <param name="input">哪一個信件匣、搜尋範圍、搜尋的字、未讀取或篩選、照什麼排、右邊正在看哪一封、從第幾封開始、上一段最後分在哪一段</param>
    public LetterList OpenList(ListInput input)
    {
        // 這個信件匣的信，搜尋所有信件匣時是每一個信件匣的信；有搜尋的字就只留對方、主旨、內文包含它的；選了未讀取、篩選就只留對得上的
        var box = new[] { input.box }.OfType<string>().Where(one => one != string.Empty).DefaultIfEmpty("inbox").First();
        var everywhere = input.scope == "all";
        var find = string.Concat(input.find).Trim();
        var pick = string.Concat(input.only);
        var unread = pick == "unread";
        var picked = Picks.ContainsKey(pick) && !unread;
        var sort = Sorts.GetValueOrDefault(string.Concat(input.sort), nameof(vw_mail.created_at));
        var dated = sort == nameof(vw_mail.created_at);
        var found = store.QueryMailItems(new PageQuery.Search
        {
            terms =
            [
                .. new[] { box }.Where(_ => !everywhere).Select(code => Is(nameof(vw_mail.box), code)),
                .. new[] { "all" }.Where(_ => everywhere).Select(scope => Is(nameof(vw_mail.scope), scope)),
                new PageQuery.Term { field = nameof(vw_mail.type), how = "not", value = Place },
                .. new[] { find }.Where(text => text != string.Empty).Select(text => new PageQuery.Term { field = nameof(vw_mail.find_text), how = "has", value = text }),
                .. Picks.Where(pair => pair.Key == pick).Select(pair => pair.Value),
            ],
            sort = sort,
            desc = input.desc != "0",
            skip = Math.Max(input.skip, 0),
            take = Most,
        });

        // 後面還有信：下一段從第幾封開始；沒有是空字串
        var next = found.skip + found.rows.Count;
        var more = new[] { next }.Where(one => one < found.total).Select(one => one.ToString()).DefaultIfEmpty(string.Empty).First();

        // 一封也沒有時寫哪一句：搜尋不到、沒有未讀取的、篩選後沒有、所有信件匣都沒有信、這個信件匣沒有信
        var blank = new[]
        {
            (when: found.total > 0, text: string.Empty),
            (when: find != string.Empty, text: "沒有符合的信"),
            (when: unread, text: "沒有未讀取的信"),
            (when: picked, text: "沒有符合的信"),
            (when: everywhere, text: "所有信件匣都沒有信"),
        }.Where(one => one.when).Select(one => one.text).DefaultIfEmpty(Blanks.GetValueOrDefault(box, "這個資料夾沒有信")).First();

        // 照日期排才分段；其他排法整段是一段，不寫名稱
        return new LetterList
        {
            blank = blank,
            next = more,
            last = string.Concat(found.rows.Select(row => row.part_text).LastOrDefault()),
            parts = [.. found.rows.GroupBy(row => new[] { string.Concat(row.part_text) }.Where(_ => dated).DefaultIfEmpty(string.Empty).First()).Select(part => new LetterPart
            {
                name = part.Key,
                again = part.Key == input.part || !dated,
                rows = [.. part.Select(row => new LetterRow
                {
                    id = string.Concat(row.id),
                    state = string.Concat(row.state),
                    who = string.Concat(row.who_text),
                    brief = string.Concat(row.brief_text),
                    subject = string.Concat(row.subject),
                    mark = string.Concat(row.mark_text),
                    place = new[] { string.Concat(row.box_text) }.Where(_ => everywhere).DefaultIfEmpty(string.Empty).First(),
                    look = Looks.GetValueOrDefault(string.Concat(row.state), string.Empty),
                    preview = string.Concat(row.preview_text),
                    active = new[] { string.Empty, "active" }[Convert.ToInt32(string.Concat(row.id) == input.at)],
                    current = new[] { null, "true" }[Convert.ToInt32(string.Concat(row.id) == input.at)],
                    form = new[] { "wmOpen", "wmNew" }[Convert.ToInt32(row.type == Draft)],
                    field = new[] { "id", "draft" }[Convert.ToInt32(row.type == Draft)],
                    flag = row.flag == "flag",
                    file = row.file_count > 0,
                    tags = Colors(row.tag).Where(one => one.on).ToList(),
                    about = Spoken(row),
                    spoken = string.Concat(new[] { "未讀，" }.Where(_ => row.state == "unread")) + Spoken(row),
                })],
            })],
        };
    }

    /// <summary>右邊看一封信；收到的、還沒看過的，記一筆看過了（剛對這封信做了事、重新畫它時不記）</summary>
    /// <param name="id">哪一封；空的是還沒選</param>
    /// <param name="stay">1 是重新畫同一封：不記看過了</param>
    /// <param name="accountId">登入的帳號編號</param>
    public Letter OpenLetter(string? id, string? stay, int accountId)
    {
        // 那一封信；草稿不在這裡看，在寫信的表單
        var found = Mine(id).Where(row => row.type != Draft).ToList();
        var kept = stay == "1";

        // 收到的、還沒看過：記一筆看過了
        store.InsertMailList([.. found.Where(row => !kept && row.type == Inbox && row.state == "unread").Select(row => new mail { type = "read", mail_id = row.id, account_id = accountId })]);

        // 「移動到」列的信件匣：草稿和現在這一個不列
        var moves = found.SelectMany(row => Rows(row.box, null).Where(one => one.code != "drafts" && one.active == string.Empty)).ToList();

        // 收到的信打開之後就是看過了；重新畫同一封時照它現在的樣子
        return found.Select(row => (row, state: new[] { string.Concat(row.state) }.Where(_ => row.type != Inbox || kept).DefaultIfEmpty("read").First())).Select(pair => new Letter
        {
            none = false,
            id = string.Concat(pair.row.id),
            type = string.Concat(pair.row.type),
            state = pair.state,
            seen = new[] { "unread", "read" }[Convert.ToInt32(pair.state == "unread")],
            seen_text = new[] { "標成未讀取", "標成已讀取" }[Convert.ToInt32(pair.state == "unread")],
            subject = string.Concat(pair.row.subject),
            state_text = string.Concat(pair.row.state_text),
            look = Looks.GetValueOrDefault(string.Concat(pair.row.state), "sp-cap"),
            from = string.Concat(pair.row.from),
            to = string.Concat(pair.row.recipient_text),
            cc = string.Concat(pair.row.cc_text),
            bcc = string.Concat(pair.row.bcc_text),
            at = string.Concat(pair.row.created_text),
            body = string.Concat(pair.row.text),
            html = string.Concat(pair.row.screen_html),
            junk = pair.row.box == "junk",
            deleted = pair.row.box == "deleted",
            flag = new[] { "flag", "unflag" }[Convert.ToInt32(pair.row.flag == "flag")],
            flagged = new[] { "false", "true" }[Convert.ToInt32(pair.row.flag == "flag")],
            tags = Colors(pair.row.tag),
            moves = moves,
            files = new FileList { id = string.Concat(pair.row.id), rows = Papers(pair.row) },
        }).DefaultIfEmpty(new Letter()).First();
    }

    /// <summary>右邊寫信的表單：打開一份已經有的草稿，或開一份新的（新寫、回覆、全部回覆、轉寄，收件者、副本和主旨帶好，內文先空一行再接簽名，轉寄的列出原信的附件）；新開的先不寫進資料庫，第一次存時才開成草稿（Save）；收件者的建議是公司人員和往來過的信箱</summary>
    /// <param name="input">怎麼開（draft、new、reply、all、forward）、哪一份草稿或原信是哪一封</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public LetterForm OpenWrite(WriteInput input, int accountId, string mailbox)
    {
        var pointed = Mine(input.id).ToList();

        // 簽名：有寫的才帶，格式和圖照設定的樣子
        var signature = Signature().Select(row => string.Concat(row.screen_html)).Where(html => html != string.Empty).ToList();

        var people = People();

        // 已經有的草稿
        var held = pointed.Where(row => input.kind == "draft" && row.type == Draft).ToList();

        // 原信：回覆、全部回覆只對收到的信，轉寄收到的、寄出的都可以；其他是新寫，沒有原信
        var source = pointed.Where(row => (input.kind is "reply" or "all" && row.type == Inbox) || (input.kind == "forward" && row.type != Draft)).ToList();

        // 沒有指到草稿就是新開的，這裡只帶好值、不寫進資料庫：回覆的收件者是原信的寄件者，全部回覆再加上原信其他的收件者、副本是原信的副本（都不含自己），轉寄是空的
        var fresh = Enumerable.Repeat(0, Convert.ToInt32(held.Count == 0)).Select(_ => new mail
        {
            type = Draft,
            sender = mailbox,
            account_id = accountId,
            mail_id = source.Select(row => (Guid?)row.id).FirstOrDefault(),
            recipients = [.. source
                .SelectMany(row => Between().Split(string.Concat(new[] { row.answer_text }.Where(_ => input.kind == "reply").Concat(new[] { row.all_text }.Where(_ => input.kind == "all")))))
                .Where(one => one != string.Empty && !one.Contains(mailbox, StringComparison.OrdinalIgnoreCase))
                .Distinct(StringComparer.OrdinalIgnoreCase)],
            cc = [.. source
                .SelectMany(row => Between().Split(string.Concat(new[] { row.answer_cc_text }.Where(_ => input.kind == "all"))))
                .Where(one => one != string.Empty && !one.Contains(mailbox, StringComparison.OrdinalIgnoreCase))
                .Distinct(StringComparer.OrdinalIgnoreCase)],
            subject = source.Select(row => new[] { row.again_text, row.forward_text }[Convert.ToInt32(input.kind == "forward")]).FirstOrDefault(),
            html = signature.Select(html => Blank + html).FirstOrDefault(),
        }).ToList();
        // 原信接在內文下面的那一段
        var quote = string.Concat(source.Select(row => row.quote_html).FirstOrDefault());

        // 表單：已經有的草稿照它現在的樣子；新開的照帶好的值，記著怎麼開、原信是哪一封，轉寄的先列原信的附件
        return held.Select(row => new LetterForm
        {
            id = string.Concat(row.id),
            kept = "1",
            to = string.Concat(row.answer_text),
            cc = string.Concat(row.answer_cc_text),
            bcc = string.Concat(row.answer_bcc_text),
            subject = string.Concat(row.subject),
            body = string.Concat(row.screen_html),
            quote_html = string.Concat(Mine(row.source_id?.ToString()).Select(one => one.quote_html).FirstOrDefault()),
            files = new FileList { id = string.Concat(row.id), edit = true, rows = Papers(row) },
            people = people,
        }).Concat(fresh.Select(row => new LetterForm
        {
            kind = string.Concat(input.kind),
            source = string.Concat(row.mail_id),
            to = string.Join(", ", row.recipients ?? []),
            cc = string.Join(", ", row.cc ?? []),
            subject = string.Concat(row.subject),
            body = string.Concat(row.html),
            quote_html = quote,
            files = new FileList { edit = true, rows = [.. source.Where(_ => input.kind == "forward").SelectMany(one => Papers(one))] },
            people = people,
        })).DefaultIfEmpty(new LetterForm()).First();
    }

    /// <summary>一份草稿、一封信的附件那一列</summary>
    /// <param name="id">哪一份草稿、哪一封信</param>
    public FileList OpenFiles(string? id) =>
        Mine(id).Select(row => new FileList { id = string.Concat(row.id), edit = row.type == Draft, rows = Papers(row) })
            .DefaultIfEmpty(new FileList()).First();

    /// <summary>下載一個附件：檔名、種類、內容；找不到是空的</summary>
    /// <param name="id">哪一個附件</param>
    public FileData? OpenFile(string? id) =>
        Whole(id).Where(row => row.type == Paper).Select(row => new FileData
        {
            name = string.Concat(row.subject),
            kind = new[] { row.content_type }.OfType<string>().Where(one => one != string.Empty).DefaultIfEmpty("application/octet-stream").First(),
            content = Convert.FromBase64String(string.Concat(row.content)),
        }).FirstOrDefault();

    /// <summary>右邊的設定：簽名，和規則那一塊；從一封收到的信的「用寄件者建立規則」打開的，停在「規則」、新增的表單填好那封信的寄件者</summary>
    /// <param name="from">從哪一封信打開；空的是從齒輪打開</param>
    public Settings OpenSettings(string? from)
    {
        var letter = Mine(from).Where(row => row.type == Inbox).ToList();

        return new()
        {
            signature = string.Concat(Signature().Select(row => row.screen_html).FirstOrDefault()),
            rule = letter.Count > 0,
            rules = OpenRules(letter.Select(_ => "new").FirstOrDefault(), from),
        };
    }

    /// <summary>設定的規則那一塊：照建立的順序每一條（條件那一行、動作那一行），和開著的那一份表單（新增的在「新增規則」的位置，編輯的在那一條的位置，帶好它現在的條件和動作）</summary>
    /// <param name="open">表單開在哪裡：new 是新增，規則的編號是編輯那一條；空的、找不到的是收起來</param>
    /// <param name="from">新增時從哪一封收到的信帶寄件者；空的是不帶</param>
    public Rules OpenRules(string? open, string? from)
    {
        var rows = store.QueryMailItems(new PageQuery.Search { terms = [Is(nameof(vw_mail.type), Rule)], sort = nameof(vw_mail.created_at), take = 500 }).rows;
        var held = rows.Where(row => string.Concat(row.id) == open).ToList();
        var sender = Mine(from).Where(row => row.type == Inbox).Select(row => string.Concat(row.address_text)).FirstOrDefault();

        // 表單上的值：編輯的是那一條現在的條件和動作，新增的是空的（從信打開的帶好寄件者）
        var values = held.SelectMany(row => Whole(string.Concat(row.id))).Select(row => Values(string.Concat(row.id), row.headers)).DefaultIfEmpty(new RuleInput { sender = sender }).First();

        return new()
        {
            rows = [.. rows.Select(row => new RuleRow { id = string.Concat(row.id), when = string.Concat(row.rule_text), then = string.Concat(row.action_text) })],
            open = new[] { string.Empty, string.Concat(open) }[Convert.ToInt32(open == "new" || held.Count > 0)],
            form = new RuleForm
            {
                values = values,
                count = CountRule(values),
                places = [.. Rows(null, null).Where(one => one.code != "drafts")],
                tags = Colors(null),
                people = People(),
            },
        };
    }

    /// <summary>規則的表單上「同時套用到現在符合的 N 封信」的 N：照表單上現在填的條件，由資料庫數收件匣和自己開的資料夾裡符合的信</summary>
    /// <param name="input">表單上現在填的條件</param>
    public int CountRule(RuleInput input) =>
        store.QueryRuleCount(JsonSerializer.Serialize(Terms(input)));

    #endregion

    #region 寫

    /// <summary>把表單上現在的字存進草稿；新開的表單（還沒有編號）第一次存時才開這份草稿：回覆、轉寄的指著原信，轉寄的帶著原信的附件（移除過的不帶）。回的編號是這份草稿</summary>
    /// <param name="input">哪一份草稿（新開的是空的）、怎麼開、原信是哪一封、移除過的原信附件、收件者、副本、密件副本、主旨、內文</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public PageData.Answer Save(SendInput input, int accountId, string mailbox)
    {
        // 那一份草稿；表單還沒有編號就是新開的
        var drafts = Mine(input.id).Where(row => row.type == Draft).ToList();
        var opening = string.Concat(input.id) == string.Empty;

        // 新開的原信：回覆、全部回覆只對收到的信，轉寄收到的、寄出的都可以；新寫的沒有
        var source = Mine(input.source).Where(row => opening && ((input.kind is "reply" or "all" && row.type == Inbox) || (input.kind == "forward" && row.type != Draft))).ToList();

        // 整列換成表單上現在的字，回的是哪一封不變；新開的是新的一列（編號空的），指著原信
        var rows = drafts.Select(row => (id: row.id ?? Guid.Empty, source: row.source_id))
            .Concat(Enumerable.Repeat(0, Convert.ToInt32(opening)).Select(_ => (id: Guid.Empty, source: source.Select(row => row.id).FirstOrDefault())))
            .Select(pair => new mail
            {
                id = pair.id,
                type = Draft,
                mail_id = pair.source,
                sender = mailbox,
                recipients = [.. Between().Split(string.Concat(input.to)).Where(one => one != string.Empty)],
                cc = [.. Between().Split(string.Concat(input.cc)).Where(one => one != string.Empty)],
                bcc = [.. Between().Split(string.Concat(input.bcc)).Where(one => one != string.Empty)],
                subject = string.Concat(input.subject).Trim(),
                html = string.Concat(input.body),
                account_id = accountId,
            }).ToList();
        store.InsertMailList(rows);

        // 轉寄新開的：原信的附件一個一個抄到這份草稿下，移除過的不抄
        var skipped = string.Concat(input.skip).Split(' ', StringSplitOptions.RemoveEmptyEntries);
        store.InsertMailList([.. rows.Where(_ => opening).SelectMany(draft => source.Where(_ => input.kind == "forward")
            .SelectMany(row => Papers(row))
            .Where(paper => !skipped.Contains(paper.id))
            .SelectMany(paper => Whole(paper.id))
            .Select(paper => new mail
            {
                type = Paper,
                mail_id = draft.id,
                subject = paper.subject,
                size = paper.file_size,
                attachments = Pack(string.Concat(paper.subject), string.Concat(paper.content), string.Concat(paper.content_type)),
                account_id = accountId,
            }))]);

        return rows.Select(row => PageData.Answer.Success("已存到草稿", row.id.ToString())).DefaultIfEmpty(PageData.Answer.Error("找不到這份草稿")).First();
    }

    /// <summary>寄出一份草稿：寄不出去回原因，什麼都不寫；寄得出去寫一封要寄的信，Kunigo.MailJob 照寄件服務的順序寄，草稿的附件跟著它</summary>
    /// <param name="input">哪一份草稿、收件者、副本、密件副本、主旨、內文</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public PageData.Answer Send(SendInput input, int accountId, string mailbox)
    {
        // 送來的值：收件者、副本、密件副本拆成一個一個，主旨去掉頭尾的空白；內文是編輯框裡的 html，有字或有圖才算有寫
        var drafts = Mine(input.id).Where(row => row.type == Draft).ToList();
        var to = Between().Split(string.Concat(input.to)).Where(one => one != string.Empty).ToList();
        var cc = Between().Split(string.Concat(input.cc)).Where(one => one != string.Empty).ToList();
        var bcc = Between().Split(string.Concat(input.bcc)).Where(one => one != string.Empty).ToList();
        var subject = string.Concat(input.subject).Trim();
        var body = string.Concat(input.body);
        var written = Unseen().Replace(body, string.Empty) != string.Empty || Picture().IsMatch(body);

        // 寄不出去的原因
        var reasons = new[]
        {
            (when: drafts.Count == 0, text: "找不到這份草稿，重新寫一封"),
            (when: to.Count == 0, text: "要填收件者"),
            (when: to.Any(one => !Address().IsMatch(one)), text: "收件者要是信箱（例：name@example.com），好幾個用逗號分開"),
            (when: cc.Any(one => !Address().IsMatch(one)), text: "副本要是信箱（例：name@example.com），好幾個用逗號分開"),
            (when: bcc.Any(one => !Address().IsMatch(one)), text: "密件副本要是信箱（例：name@example.com），好幾個用逗號分開"),
            (when: subject == string.Empty, text: "要填主旨"),
            (when: subject.Length > SubjectMost, text: "主旨最多 " + SubjectMost + " 個字"),
            (when: !written, text: "要填內文"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 回覆、轉寄的：空一行，原信那一段（一條線、寄件者、寄件日期、收件者、主旨、內文）附在最後
        var quotes = drafts.SelectMany(row => Mine(row.source_id?.ToString())).Select(row => string.Concat(row.quote_html));

        // 寫一封要寄的信：寄件人是自己的公司信箱；它指著那一份草稿，草稿就不再出現，附件還掛在草稿下
        var letter = new mail
        {
            type = "mail",
            mail_id = drafts[0].id,
            sender = mailbox,
            recipients = to,
            cc = cc,
            bcc = bcc,
            subject = subject,
            html = string.Join(Blank, new[] { body }.Concat(quotes)),
            account_id = accountId,
        };
        store.InsertMailList([letter]);

        return PageData.Answer.Success("已排進寄件備份 " + subject, letter.id.ToString(), subject);
    }

    /// <summary>捨棄一份草稿：草稿和它的附件一起刪掉</summary>
    /// <param name="id">哪一份草稿</param>
    public PageData.Answer Drop(string? id)
    {
        var drafts = Mine(id).Where(row => row.type == Draft).ToList();
        store.DeleteMailList([.. drafts.SelectMany(row => Papers(row).Select(paper => (Guid?)Guid.Parse(paper.id)).Append(row.id)).OfType<Guid>()]);

        return drafts.Select(_ => PageData.Answer.Success("已捨棄草稿")).DefaultIfEmpty(PageData.Answer.Error("找不到這份草稿")).First();
    }

    /// <summary>在一份草稿上加一個附件</summary>
    /// <param name="id">哪一份草稿</param>
    /// <param name="name">檔名</param>
    /// <param name="kind">檔的種類（例：application/pdf）</param>
    /// <param name="content">檔的內容</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer Attach(string? id, string name, string kind, byte[] content, int accountId)
    {
        var drafts = Mine(id).Where(row => row.type == Draft).ToList();

        // 加不上去的原因
        var reasons = new[]
        {
            (when: drafts.Count == 0, text: "找不到這份草稿"),
            (when: content.Length == 0, text: "「" + name + "」是空的檔"),
            (when: drafts.Sum(row => (long)(row.file_size ?? 0)) + content.Length > FilesMost, text: "附件合計最多 20MB"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 一個檔一列，掛在這份草稿下
        var file = string.Concat(Path.GetFileName(name).Take(255));
        store.InsertMailList([new mail
        {
            type = Paper,
            mail_id = drafts[0].id,
            subject = file,
            size = content.Length,
            attachments = Pack(file, Convert.ToBase64String(content), kind),
            account_id = accountId,
        }]);

        return PageData.Answer.Success("已加上 " + file);
    }

    /// <summary>從草稿拿掉一個附件</summary>
    /// <param name="id">哪一個附件</param>
    public PageData.Answer Detach(string? id)
    {
        // 只拿得掉掛在草稿下的檔
        var papers = Whole(id).Where(row => row.type == Paper && Mine(row.file_id?.ToString()).Any(draft => draft.type == Draft)).ToList();
        store.DeleteMailList([.. papers.Select(row => row.id).OfType<Guid>()]);

        return papers.Select(row => PageData.Answer.Success("已移除 " + row.subject)).DefaultIfEmpty(PageData.Answer.Error("找不到這個附件")).First();
    }

    /// <summary>對一封信記一筆：標成已讀取、未讀取，加上或拿掉旗標，加上或拿掉一種分類</summary>
    /// <param name="input">哪一封、做什麼（read、unread、flag、unflag、tag、untag）、哪一種分類</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer Mark(MarkInput input, int accountId)
    {
        var letters = Mine(input.id).Where(row => row.type != Draft).ToList();
        var what = string.Concat(input.what);
        var tagging = what is "tag" or "untag";

        // 記不了的原因
        var reasons = new[]
        {
            (when: letters.Count == 0, text: "找不到這封信"),
            (when: !Marks.Contains(what), text: "沒有這個動作"),
            (when: what is "read" or "unread" && letters.Any(row => row.type != Inbox), text: "收到的信才能標成已讀取、未讀取"),
            (when: tagging && !Tags.ContainsKey(string.Concat(input.value)), text: "沒有這種分類"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        store.InsertMailList([new mail { type = what, mail_id = letters[0].id, outcome = new[] { input.value }.Where(_ => tagging).FirstOrDefault(), account_id = accountId }]);

        return PageData.Answer.Success("已記下", string.Concat(letters[0].id));
    }

    /// <summary>把一封信搬到一個信件匣：刪除是搬到刪除的郵件，永久刪除只有在刪除的郵件裡的信可以</summary>
    /// <param name="input">哪一封、搬到哪一個信件匣的代號</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer Move(MoveInput input, int accountId)
    {
        var letters = Mine(input.id).Where(row => row.type != Draft).ToList();
        var box = string.Concat(input.box);
        var folders = Rows(null, null).Where(one => one.own).Select(one => one.code).ToList();

        // 搬不了的原因
        var reasons = new[]
        {
            (when: letters.Count == 0, text: "找不到這封信"),
            (when: !Places.Contains(box) && !folders.Contains(box), text: "找不到這個信件匣"),
            (when: box == "gone" && letters.Any(row => row.box != "deleted"), text: "在刪除的郵件裡的信才能永久刪除"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        store.InsertMailList([new mail { type = "move", mail_id = letters[0].id, box = box, account_id = accountId }]);

        return PageData.Answer.Success("已移動", string.Concat(letters[0].id));
    }

    /// <summary>把一個信件匣裡的信全部標成已讀取：裡面每一封還沒看過的收到的信記一筆看過了</summary>
    /// <param name="box">哪一個信件匣的代號（收件匣、垃圾郵件、自己開的資料夾）</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer ReadAll(string? box, int accountId)
    {
        var held = Rows(null, null).Where(one => one.all && one.code == box).ToList();

        // 那個信件匣裡還沒看過的收到的信
        var letters = held.SelectMany(one => store.QueryMailItems(new PageQuery.Search
        {
            terms = [Is(nameof(vw_mail.box), one.code), Is(nameof(vw_mail.type), Inbox), Is(nameof(vw_mail.state), "unread")],
            take = 100000,
        }).rows).ToList();

        store.InsertMailList([.. letters.Select(row => new mail { type = "read", mail_id = row.id, account_id = accountId })]);

        return held.Select(one => PageData.Answer.Success("已把「" + one.name + "」全部標成已讀取")).DefaultIfEmpty(PageData.Answer.Error("找不到這個信件匣")).First();
    }

    /// <summary>存簽名：一個人一份，有就整份換掉；沒有字也沒有圖的是不帶簽名。純文字版和字數（最多 1,000 個字，換行、圖不算）由資料庫照 html 算、擋</summary>
    /// <param name="input">簽名（編輯框裡的 html）</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer SaveSignature(SignatureInput input, int accountId)
    {
        var held = Signature().ToList();

        try
        {
            store.InsertMailList([new mail { id = held.Select(row => row.id ?? Guid.Empty).FirstOrDefault(), type = Sign, html = string.Concat(input.text), account_id = accountId }]);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { ConstraintName: { } name } && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        return PageData.Answer.Success("已儲存");
    }

    /// <summary>新增一條收信規則，或存一條規則的修改：好幾個條件（填了的全部符合才算）、好幾個動作；勾了「同時套用到現在符合的信」時，存好由資料庫對現在符合的信做一次。之後進收件匣的信由資料庫照規則做</summary>
    /// <param name="input">哪一條（新增是空的）、每個條件、勾了的動作和動作要的信件匣或分類、要不要同時套用</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer SaveRule(RuleInput input, int accountId)
    {
        var editing = !string.IsNullOrEmpty(input.id);
        var held = Whole(input.id).Where(row => row.type == Rule).ToList();
        var terms = Terms(input);
        var acts = Acts(input);
        var places = Rows(null, null).Where(one => one.code != "drafts").Select(one => one.code).ToList();

        // 存不了的原因
        var reasons = new[]
        {
            (when: editing && held.Count == 0, text: "找不到這條規則"),
            (when: terms.Count == 0, text: "至少填一個條件"),
            (when: acts.Count == 0, text: "至少勾一個動作"),
            (when: terms.Values.OfType<string>().Any(one => one.Length > RuleMost), text: "每個條件最多 " + RuleMost + " 個字"),
            (when: input.move && !places.Contains(string.Concat(input.box)), text: "要選資料夾"),
            (when: input.tag && !Tags.ContainsKey(string.Concat(input.color)), text: "要選分類"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        var rule = new mail
        {
            id = held.Select(row => row.id ?? Guid.Empty).FirstOrDefault(),
            type = Rule,
            headers = JsonSerializer.Serialize(new Dictionary<string, Dictionary<string, object>> { ["when"] = terms, ["then"] = acts }),
            account_id = accountId,
        };

        try
        {
            store.InsertMailList([rule]);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { ConstraintName: { } name } && Checks.ContainsKey(name))
        {
            return PageData.Answer.Error(Checks[name]);
        }

        // 同時套用到現在符合的信：資料庫做，回做了幾封
        var done = new[] { rule.id }.Where(_ => input.now).Select(store.InsertRuleApply).ToList();

        return PageData.Answer.Success(new[] { "已建立規則", "已儲存規則" }[Convert.ToInt32(editing)] + string.Concat(done.Select(count => "，套用到 " + count + " 封信")), rule.id.ToString());
    }

    /// <summary>刪除一條收信規則</summary>
    /// <param name="id">哪一條</param>
    public PageData.Answer DropRule(string? id)
    {
        var rules = Whole(id).Where(row => row.type == Rule).ToList();
        store.DeleteMailList([.. rules.Select(row => row.id).OfType<Guid>()]);

        return rules.Select(_ => PageData.Answer.Success("已刪除規則")).DefaultIfEmpty(PageData.Answer.Error("找不到這條規則")).First();
    }

    /// <summary>開一個資料夾或子資料夾，或把自己開的資料夾改名（上一層不變）</summary>
    /// <param name="input">哪一個資料夾（空的是新開）、名稱、上一層資料夾（開子資料夾時）</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer SaveFolder(FolderInput input, int accountId)
    {
        var name = string.Concat(input.name).Trim();
        var boxes = Rows(null, null);
        var renaming = !string.IsNullOrEmpty(input.id);
        var held = boxes.Where(one => one.own && one.id == input.id).ToList();
        var under = boxes.Where(one => one.own && one.id == input.parent).ToList();

        // 存不了的原因
        var reasons = new[]
        {
            (when: renaming && held.Count == 0, text: "找不到這個資料夾"),
            (when: !renaming && !string.IsNullOrEmpty(input.parent) && under.Count == 0, text: "找不到上一層資料夾"),
            (when: name.Length is 0 or > NameMost, text: "名稱要 1–" + NameMost + " 個字"),
            (when: boxes.Any(one => one.name == name && one.id != input.id), text: "已經有這個資料夾"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        var folder = new mail
        {
            id = held.Select(one => Guid.Parse(one.id)).FirstOrDefault(),
            type = "folder",
            subject = name,
            mail_id = held.Select(one => one.parent).Concat(under.Select(one => one.id)).Where(one => one != string.Empty).Select(one => (Guid?)Guid.Parse(one)).FirstOrDefault(),
            account_id = accountId,
        };
        store.InsertMailList([folder]);

        return PageData.Answer.Success("已存好 " + name, folder.id.ToString(), name);
    }

    /// <summary>刪除一個自己開的資料夾；子資料夾由資料庫一起刪，裡面的信由資料庫算在刪除的郵件</summary>
    /// <param name="id">哪一個資料夾</param>
    public PageData.Answer DropFolder(string? id)
    {
        var held = Rows(null, null).Where(one => one.own && one.id == id).ToList();
        store.DeleteMailList([.. held.Select(one => Guid.Parse(one.id))]);

        return held.Select(one => PageData.Answer.Success("已刪除 " + one.name)).DefaultIfEmpty(PageData.Answer.Error("找不到這個資料夾")).First();
    }

    #endregion

    #region 共用

    /// <summary>一個條件：那一欄的值一樣</summary>
    /// <param name="field">哪一欄</param>
    /// <param name="value">值</param>
    private static PageQuery.Term Is(string field, string value) => new() { field = field, value = value };

    /// <summary>編號指到的那一列（信、草稿、附件都算）；編號不對、沒有這一列是空的</summary>
    /// <param name="id">那一列的編號</param>
    private IEnumerable<vw_mail> Whole(string? id) =>
        new[] { Guid.TryParse(id, out var key) ? key : Guid.Empty }
            .Where(one => one != Guid.Empty)
            .Select(store.QueryMailItem).OfType<vw_mail>();

    /// <summary>編號指到的那一封自己的信（自己寄的、收到的、草稿）；編號不對、沒有這一封、不是這三種、已經永久刪除，都是空的</summary>
    /// <param name="id">那一封信的編號</param>
    private IEnumerable<vw_mail> Mine(string? id) =>
        Whole(id).Where(row => row.type is Inbox or Outbox or Draft && row.box != "gone");

    /// <summary>每一個信件匣：固定的五個在前面，自己開的資料夾接在後面（子資料夾在上一層底下）；代號對得上的那一個是現在看的，都對不上就是收件匣；收起來的資料夾底下每一層都不列</summary>
    /// <param name="at">現在看哪一個信件匣的代號</param>
    /// <param name="shut">收起來的資料夾的編號，用空白隔開</param>
    private List<BoxRow> Rows(string? at, string? shut)
    {
        var found = store.QueryMailItems(new PageQuery.Search { terms = [Is(nameof(vw_mail.type), Place)], sort = nameof(vw_mail.position), take = 500 }).rows;
        var now = found.Select(row => string.Concat(row.box)).Where(code => code == at).DefaultIfEmpty("inbox").First();
        var closed = string.Concat(shut).Split(' ', StringSplitOptions.RemoveEmptyEntries);

        return [.. found.Select(row => string.Concat(row.box)).Zip(found, (code, row) => new BoxRow
        {
            id = string.Concat(row.id),
            code = code,
            name = string.Concat(row.subject),
            icon = Icons.GetValueOrDefault(code, "folder"),
            count = string.Concat(row.count_text),
            own = !Icons.ContainsKey(code),
            all = code is "inbox" or "junk" || !Icons.ContainsKey(code),
            who = new[] { "寄件者", "收件者" }[Convert.ToInt32(code is "sent" or "drafts")],
            active = new[] { string.Empty, "active" }[Convert.ToInt32(code == now)],
            current = new[] { null, "true" }[Convert.ToInt32(code == now)],
            depth = row.depth ?? 0,
            parent = string.Concat(row.source_id),
            kids = row.child_count > 0,
            open = new[] { "true", "false" }[Convert.ToInt32(closed.Contains(string.Concat(row.id)))],
            hidden = string.Concat(row.trail).Split(' ', StringSplitOptions.RemoveEmptyEntries).Any(closed.Contains),
        })];
    }

    /// <summary>信箱的建議：辦好的公司人員（照名字排），再來是往來過的信箱（照名字排）</summary>
    private List<PersonRow> People() =>
        [.. org.QueryPrincipalItems(new OrgStore.Search
        {
            terms =
            [
                new OrgStore.Term { field = nameof(vw_principal.type), value = "user" },
                new OrgStore.Term { field = nameof(vw_principal.state), value = "ready" },
                new OrgStore.Term { field = nameof(vw_principal.email), how = "has", value = "@" },
            ],
            sort = nameof(vw_principal.name),
            take = 1000,
        }).rows.Select(row => new PersonRow { name = string.Concat(row.name), address = string.Concat(row.email) })
            .Concat(store.QueryMailItems(new PageQuery.Search { terms = [Is(nameof(vw_mail.type), Contact)], sort = nameof(vw_mail.who_text), take = 1000 }).rows
                .Select(row => new PersonRow { name = string.Concat(row.who_text), address = string.Concat(row.answer_text) }))
            .DistinctBy(one => one.address.ToLowerInvariant())];

    /// <summary>自己的簽名那一列（連同簽名的字）；還沒存過是空的</summary>
    private IEnumerable<vw_mail> Signature() =>
        store.QueryMailItems(new PageQuery.Search { terms = [Is(nameof(vw_mail.type), Sign)], take = 1 }).rows
            .SelectMany(row => Whole(row.id?.ToString()));

    /// <summary>一封信、一份草稿的每一個附件：檔名和大小，照加進來的先後</summary>
    /// <param name="letter">那一封信、那一份草稿</param>
    private List<FileRow> Papers(vw_mail letter) =>
        [.. new[] { letter }.Where(row => row.file_count > 0)
            .SelectMany(row => store.QueryMailItems(new PageQuery.Search
            {
                terms = [Is(nameof(vw_mail.type), Paper), Is(nameof(vw_mail.file_id), string.Concat(row.file_id))],
                sort = nameof(vw_mail.created_at),
                take = 500,
            }).rows)
            .Select(row => new FileRow { id = string.Concat(row.id), name = string.Concat(row.subject), size = string.Concat(row.size_text) })];

    /// <summary>六種分類，這封信有的那幾種是選了的</summary>
    /// <param name="tag">這封信的分類：代號用空白隔開</param>
    private static List<TagRow> Colors(string? tag)
    {
        var held = string.Concat(tag).Split(' ', StringSplitOptions.RemoveEmptyEntries);

        return [.. Tags.Select(pair => new TagRow
        {
            code = pair.Key,
            name = pair.Value,
            on = held.Contains(pair.Key),
            what = new[] { "tag", "untag" }[Convert.ToInt32(held.Contains(pair.Key))],
            pressed = new[] { "false", "true" }[Convert.ToInt32(held.Contains(pair.Key))],
        })];
    }

    /// <summary>清單上一封信念出來的名稱（未讀之外）：對方、主旨、時間，後面接寄送的狀態、有附件、有旗標、分類</summary>
    /// <param name="row">那一封信</param>
    private static string Spoken(vw_mail row) =>
        string.Join("，", new[]
        {
            string.Concat(row.who_text),
            new[] { string.Concat(row.subject) }.Where(text => text != string.Empty).DefaultIfEmpty("沒有主旨").First(),
            string.Concat(row.brief_text).Replace("(", string.Empty).Replace(")", string.Empty).Trim(),
            string.Concat(row.mark_text),
            new[] { "有附件" }.Where(_ => row.file_count > 0).DefaultIfEmpty(string.Empty).First(),
            new[] { "有旗標" }.Where(_ => row.flag == "flag").DefaultIfEmpty(string.Empty).First(),
        }.Concat(Colors(row.tag).Where(one => one.on).Select(one => one.name)).Where(text => text != string.Empty));

    /// <summary>規則的條件，資料庫存的形狀：填了的字（去掉前後空白）和勾了的有附件，沒填的沒有那個鍵</summary>
    /// <param name="input">表單上的值</param>
    private static Dictionary<string, object> Terms(RuleInput input) =>
        new[] { ("sender", input.sender), ("recipient", input.recipient), ("subject", input.subject), ("body", input.body), ("without", input.without) }
            .Select(one => (key: one.Item1, text: string.Concat(one.Item2).Trim()))
            .Where(one => one.text != string.Empty)
            .Select(one => KeyValuePair.Create(one.key, (object)one.text))
            .Concat(new[] { KeyValuePair.Create("attachment", (object)true) }.Where(_ => input.attachment))
            .ToDictionary();

    /// <summary>規則的動作，資料庫存的形狀：勾了的才有那個鍵；移到資料夾的值是信件匣的代號，加分類的值是分類的代號，其他是 true</summary>
    /// <param name="input">表單上的值</param>
    private static Dictionary<string, object> Acts(RuleInput input) =>
        new[] { (on: input.move, key: "move", value: (object)string.Concat(input.box)), (on: input.read, key: "read", value: true), (on: input.flag, key: "flag", value: true),
                (on: input.tag, key: "tag", value: string.Concat(input.color)), (on: input.delete, key: "delete", value: true) }
            .Where(one => one.on)
            .ToDictionary(one => one.key, one => one.value);

    /// <summary>一條規則現在的條件和動作，換回表單上的值（編輯時帶進表單）</summary>
    /// <param name="id">那一條的編號</param>
    /// <param name="headers">vw_mail 的 headers：{"when": {…}, "then": {…}}</param>
    private static RuleInput Values(string id, string? headers)
    {
        var root = JsonNode.Parse(new[] { string.Concat(headers) }.Where(one => one != string.Empty).DefaultIfEmpty("{}").First());
        var terms = root?["when"];
        var acts = root?["then"];

        return new RuleInput
        {
            id = id,
            sender = (string?)terms?["sender"],
            recipient = (string?)terms?["recipient"],
            subject = (string?)terms?["subject"],
            body = (string?)terms?["body"],
            without = (string?)terms?["without"],
            attachment = (bool?)terms?["attachment"] ?? false,
            move = acts?["move"] is not null,
            box = (string?)acts?["move"],
            read = acts?["read"] is not null,
            flag = acts?["flag"] is not null,
            tag = acts?["tag"] is not null,
            color = (string?)acts?["tag"],
            delete = acts?["delete"] is not null,
        };
    }

    /// <summary>一個檔包成資料庫存的形狀：只有一個元素的 JSON 陣列，元素是檔名、內容（base64）、種類</summary>
    /// <param name="name">檔名</param>
    /// <param name="content">內容（base64）</param>
    /// <param name="kind">檔的種類</param>
    private static string Pack(string name, string content, string kind) =>
        JsonSerializer.Serialize(new[] { new Dictionary<string, string> { ["filename"] = name, ["content"] = content, ["content_type"] = kind } });

    #endregion

    #region 模型

    /// <summary>左邊那一欄</summary>
    public class Boxes
    {
        /// <summary>自己的公司信箱</summary>
        public string mailbox { get; set; } = string.Empty;

        /// <summary>現在看的信件匣的代號</summary>
        public string box { get; set; } = "inbox";

        /// <summary>現在看的信件匣的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>現在看的信件匣的圖示</summary>
        public string icon { get; set; } = "inbox";

        /// <summary>現在看的信件匣右邊寫的數字</summary>
        public string count { get; set; } = string.Empty;

        /// <summary>固定的信件匣：收件匣、草稿、寄件備份、刪除的郵件、垃圾郵件</summary>
        public List<BoxRow> rows { get; set; } = [];

        /// <summary>自己開的資料夾</summary>
        public List<BoxRow> folders { get; set; } = [];
    }

    /// <summary>一個信件匣</summary>
    public class BoxRow
    {
        /// <summary>編號；自己開的資料夾改名、刪除時用</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>代號：inbox、drafts、sent、deleted、junk，自己開的資料夾是它的編號</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>圖示的名字</summary>
        public string icon { get; set; } = string.Empty;

        /// <summary>右邊寫的數字：幾封未讀（例：3）或裡面有幾封（例：[11]）；沒有是空字串</summary>
        public string count { get; set; } = string.Empty;

        /// <summary>是不是自己開的資料夾</summary>
        public bool own { get; set; }

        /// <summary>右邊的「⋯」有沒有「全部標成已讀取」：收件匣、垃圾郵件、自己開的資料夾有</summary>
        public bool all { get; set; }

        /// <summary>第幾層：固定的信件匣和最上層的資料夾是 0</summary>
        public int depth { get; set; }

        /// <summary>上一層資料夾的編號；最上層是空字串</summary>
        public string parent { get; set; } = string.Empty;

        /// <summary>底下有沒有子資料夾</summary>
        public bool kids { get; set; }

        /// <summary>子資料夾展開著是 true，收起來是 false</summary>
        public string open { get; set; } = "true";

        /// <summary>上面有一層收起來了：這一個不列</summary>
        public bool hidden { get; set; }

        /// <summary>這個信件匣的清單裡「對方」叫什麼：寄件者、收件者</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>現在看的那一個是 active，其他是空字串</summary>
        public string active { get; set; } = string.Empty;

        /// <summary>現在看的那一個是 true，其他沒有</summary>
        public string? current { get; set; }
    }

    /// <summary>清單要看的：哪一個信件匣、搜尋的字、篩選、排序、右邊正在看哪一封</summary>
    public class ListInput
    {
        /// <summary>信件匣的代號</summary>
        [StringLength(40)]
        public string? box { get; set; }

        /// <summary>搜尋的字</summary>
        [StringLength(100)]
        public string? find { get; set; }

        /// <summary>unread 是只看未讀取；篩選的 flag 有旗標、file 有附件、red 到 purple 是那一種分類；其他是全部</summary>
        [StringLength(20)]
        public string? only { get; set; }

        /// <summary>all 是搜尋所有信件匣；其他是目前信件匣</summary>
        [StringLength(10)]
        public string? scope { get; set; }

        /// <summary>照什麼排：date 日期、who 對方、subject 主旨</summary>
        [StringLength(20)]
        public string? sort { get; set; }

        /// <summary>0 是由小到大（最舊在上面、A 到 Z）；其他是由大到小</summary>
        [StringLength(1)]
        public string? desc { get; set; }

        /// <summary>右邊正在看的那一封的編號</summary>
        [StringLength(64)]
        public string? at { get; set; }

        /// <summary>從第幾封開始拿（第一段是 0）</summary>
        public int skip { get; set; }

        /// <summary>上一段最後一封分在哪一段（今天、昨天、本週、上週、更早）；第一段是空的</summary>
        [StringLength(20)]
        public string? part { get; set; }
    }

    /// <summary>中間的清單</summary>
    public class LetterList
    {
        /// <summary>一封也沒有時寫的那一句；有信是空字串</summary>
        public string blank { get; set; } = string.Empty;

        /// <summary>後面還有信時，下一段從第幾封開始；沒有是空字串</summary>
        public string next { get; set; } = string.Empty;

        /// <summary>這一段最後一封分在哪一段（今天、昨天、本週、上週、更早）</summary>
        public string last { get; set; } = string.Empty;

        /// <summary>一段一段的信</summary>
        public List<LetterPart> parts { get; set; } = [];
    }

    /// <summary>清單的一段</summary>
    public class LetterPart
    {
        /// <summary>今天、昨天、本週、上週、更早；不分段時是空字串</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>這一段的名稱不寫：上一段已經寫過，或不分段</summary>
        public bool again { get; set; }

        /// <summary>這一段的信</summary>
        public List<LetterRow> rows { get; set; } = [];
    }

    /// <summary>清單的一封信</summary>
    public class LetterRow
    {
        /// <summary>編號</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>狀態的代號（例：unread、queued、draft）</summary>
        public string state { get; set; } = string.Empty;

        /// <summary>對方：收到的信是寄件人，寄出的信、草稿是收件人</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>清單上寫的時間</summary>
        public string brief { get; set; } = string.Empty;

        /// <summary>主旨</summary>
        public string subject { get; set; } = string.Empty;

        /// <summary>內文開頭前面寫的狀態：還沒寄出的才有</summary>
        public string mark { get; set; } = string.Empty;

        /// <summary>搜尋所有信件匣時寫它在哪一個信件匣；其他是空字串</summary>
        public string place { get; set; } = string.Empty;

        /// <summary>狀態那幾個字的類別：被拒、不確定是紅字</summary>
        public string look { get; set; } = string.Empty;

        /// <summary>內文的開頭</summary>
        public string preview { get; set; } = string.Empty;

        /// <summary>右邊正在看的那一封是 active，其他是空字串</summary>
        public string active { get; set; } = string.Empty;

        /// <summary>右邊正在看的那一封是 true，其他沒有</summary>
        public string? current { get; set; }

        /// <summary>點了屬於哪一份表單：wmOpen 看信，草稿是 wmNew 寫信</summary>
        public string form { get; set; } = "wmOpen";

        /// <summary>送出去的欄名：看信是 id，草稿是 draft</summary>
        public string field { get; set; } = "id";

        /// <summary>有沒有旗標</summary>
        public bool flag { get; set; }

        /// <summary>有沒有附件</summary>
        public bool file { get; set; }

        /// <summary>這封信有的分類</summary>
        public List<TagRow> tags { get; set; } = [];

        /// <summary>念出來的名稱（未讀之外）：對方、主旨、時間、狀態；看過之後清單上那一封換回這個</summary>
        public string about { get; set; } = string.Empty;

        /// <summary>念出來的名稱：未讀的前面多「未讀」（例：未讀，王小美，報價單請確認，週二 下午 12:40，有附件）</summary>
        public string spoken { get; set; } = string.Empty;
    }

    /// <summary>一種分類</summary>
    public class TagRow
    {
        /// <summary>代號（例：red）</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>名稱（例：紅色類別）</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>這封信有沒有這一種</summary>
        public bool on { get; set; }

        /// <summary>按了要記的事：沒有的是 tag，有的是 untag</summary>
        public string what { get; set; } = "tag";

        /// <summary>有這一種是 true，沒有是 false</summary>
        public string pressed { get; set; } = "false";
    }

    /// <summary>右邊看的一封信</summary>
    public class Letter
    {
        /// <summary>還沒選信</summary>
        public bool none { get; set; } = true;

        /// <summary>編號</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>sent 自己寄的、received 收到的</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>狀態的代號</summary>
        public string state { get; set; } = string.Empty;

        /// <summary>「⋯」裡標成已讀取、未讀取那一項要記的事：未讀的是 read，已讀的是 unread</summary>
        public string seen { get; set; } = "unread";

        /// <summary>「⋯」裡那一項的字：標成已讀取、標成未讀取</summary>
        public string seen_text { get; set; } = "標成未讀取";

        /// <summary>主旨</summary>
        public string subject { get; set; } = string.Empty;

        /// <summary>狀態，畫面上顯示的字</summary>
        public string state_text { get; set; } = string.Empty;

        /// <summary>狀態那一行的類別：被拒、不確定是紅字，其他是說明小字</summary>
        public string look { get; set; } = "sp-cap";

        /// <summary>寄件人</summary>
        public string from { get; set; } = string.Empty;

        /// <summary>收件者</summary>
        public string to { get; set; } = string.Empty;

        /// <summary>副本；沒有是空字串</summary>
        public string cc { get; set; } = string.Empty;

        /// <summary>密件副本；沒有是空字串</summary>
        public string bcc { get; set; } = string.Empty;

        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>內文（純文字）：沒有 html 版的信照它顯示</summary>
        public string body { get; set; } = string.Empty;

        /// <summary>內文照信的格式（html，圖是 data: 網址）；只有純文字的是空字串</summary>
        public string html { get; set; } = string.Empty;

        /// <summary>在垃圾郵件裡</summary>
        public bool junk { get; set; }

        /// <summary>在刪除的郵件裡</summary>
        public bool deleted { get; set; }

        /// <summary>按旗標要記的事：沒有旗標是 flag，有是 unflag</summary>
        public string flag { get; set; } = "flag";

        /// <summary>有旗標是 true，沒有是 false</summary>
        public string flagged { get; set; } = "false";

        /// <summary>六種分類，這封信有的是選了的</summary>
        public List<TagRow> tags { get; set; } = [];

        /// <summary>可以搬去的信件匣</summary>
        public List<BoxRow> moves { get; set; } = [];

        /// <summary>附件</summary>
        public FileList files { get; set; } = new();
    }

    /// <summary>一封信、一份草稿的附件那一列</summary>
    public class FileList
    {
        /// <summary>哪一封信、哪一份草稿</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>能不能移除：草稿可以</summary>
        public bool edit { get; set; }

        /// <summary>每一個附件</summary>
        public List<FileRow> rows { get; set; } = [];
    }

    /// <summary>一個附件</summary>
    public class FileRow
    {
        /// <summary>編號</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>檔名</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>大小，畫面上顯示的字（例：245 KB）</summary>
        public string size { get; set; } = string.Empty;
    }

    /// <summary>下載的一個附件</summary>
    public class FileData
    {
        /// <summary>檔名</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>檔的種類（例：application/pdf）</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>內容</summary>
        public byte[] content { get; set; } = [];
    }

    /// <summary>寫信的表單要怎麼開</summary>
    public class WriteInput
    {
        /// <summary>draft 打開已經有的草稿、new 新寫、reply 回覆、all 全部回覆、forward 轉寄</summary>
        [StringLength(20)]
        public string? kind { get; set; }

        /// <summary>哪一份草稿，或回覆、轉寄的是哪一封</summary>
        [StringLength(64)]
        public string? id { get; set; }
    }

    /// <summary>寫信的表單一開始的樣子</summary>
    public class LetterForm
    {
        /// <summary>這份草稿的編號；新開的還沒存過是空字串，第一次存時才有</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>新開的是怎麼開的：new、reply、all、forward；打開已經有的草稿是空字串</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>新開的回覆、轉寄的是哪一封；新寫的、已經有的草稿是空字串</summary>
        public string source { get; set; } = string.Empty;

        /// <summary>離開表單時要不要留著：打開已經有的草稿是 1；新開的是空的，打過字、加過附件才留</summary>
        public string? kept { get; set; }

        /// <summary>收件者</summary>
        public string to { get; set; } = string.Empty;

        /// <summary>副本；沒有是空字串</summary>
        public string cc { get; set; } = string.Empty;

        /// <summary>密件副本；沒有是空字串</summary>
        public string bcc { get; set; } = string.Empty;

        /// <summary>主旨</summary>
        public string subject { get; set; } = string.Empty;

        /// <summary>內文：編輯框裡的 html（新開的先空一行再接簽名）</summary>
        public string body { get; set; } = string.Empty;

        /// <summary>接在內文下面的原信（html）：一條線、寄件者、寄件日期、收件者、副本、主旨、原信的內文；新寫的是空字串</summary>
        public string quote_html { get; set; } = string.Empty;

        /// <summary>附件</summary>
        public FileList files { get; set; } = new();

        /// <summary>收件者的建議：公司人員在前，往來過的信箱在後</summary>
        public List<PersonRow> people { get; set; } = [];
    }

    /// <summary>收件者的一個建議</summary>
    public class PersonRow
    {
        /// <summary>名字；沒有名字的是信箱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>信箱</summary>
        public string address { get; set; } = string.Empty;
    }

    /// <summary>右邊的設定</summary>
    public class Settings
    {
        /// <summary>簽名（html，格式和圖照編輯框裡的樣子）；還沒設是空字串</summary>
        public string signature { get; set; } = string.Empty;

        /// <summary>打開時停在「規則」（從一封信的「用寄件者建立規則」打開）；false 停在「簽名」</summary>
        public bool rule { get; set; }

        /// <summary>規則那一塊</summary>
        public Rules rules { get; set; } = new();
    }

    /// <summary>設定的規則那一塊</summary>
    public class Rules
    {
        /// <summary>每一條規則，照建立的順序</summary>
        public List<RuleRow> rows { get; set; } = [];

        /// <summary>表單開在哪裡：new 是新增，規則的編號是編輯那一條，空字串是收起來</summary>
        public string open { get; set; } = string.Empty;

        /// <summary>開著的那一份表單</summary>
        public RuleForm form { get; set; } = new();
    }

    /// <summary>一條規則</summary>
    public class RuleRow
    {
        /// <summary>編號</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>「符合：」後面的字：填了的每個條件</summary>
        public string when { get; set; } = string.Empty;

        /// <summary>「動作：」後面的字：勾了的每個動作</summary>
        public string then { get; set; } = string.Empty;
    }

    /// <summary>規則的表單</summary>
    public class RuleForm
    {
        /// <summary>表單上的值：編輯的是那一條現在的條件和動作，新增的是空的（從信打開的帶好寄件者）</summary>
        public RuleInput values { get; set; } = new();

        /// <summary>照表單上的條件，現在符合的有幾封</summary>
        public int count { get; set; }

        /// <summary>移到資料夾可以選的信件匣（草稿不列）</summary>
        public List<BoxRow> places { get; set; } = [];

        /// <summary>加分類可以選的六種分類</summary>
        public List<TagRow> tags { get; set; } = [];

        /// <summary>寄件者、收件者那兩格的建議：公司人員在前，往來過的信箱在後</summary>
        public List<PersonRow> people { get; set; } = [];
    }

    /// <summary>存簽名時送來的</summary>
    public class SignatureInput
    {
        /// <summary>簽名：編輯框裡的 html（圖是 data: 網址，一張最多 1MB，長度不在這裡限）</summary>
        public string? text { get; set; }
    }

    /// <summary>建立、儲存規則和算符合幾封時送來的：條件的每一格、勾了的動作、要不要同時套用</summary>
    public class RuleInput
    {
        /// <summary>哪一條；新增是空的</summary>
        [StringLength(64)]
        public string? id { get; set; }

        /// <summary>寄件者包含</summary>
        [StringLength(400)]
        public string? sender { get; set; }

        /// <summary>收件者或副本包含</summary>
        [StringLength(400)]
        public string? recipient { get; set; }

        /// <summary>主旨包含</summary>
        [StringLength(400)]
        public string? subject { get; set; }

        /// <summary>內文包含</summary>
        [StringLength(400)]
        public string? body { get; set; }

        /// <summary>不包含這些字（主旨和內文都沒有）</summary>
        [StringLength(400)]
        public string? without { get; set; }

        /// <summary>有附件</summary>
        public bool attachment { get; set; }

        /// <summary>移到資料夾</summary>
        public bool move { get; set; }

        /// <summary>移到哪一個信件匣的代號</summary>
        [StringLength(64)]
        public string? box { get; set; }

        /// <summary>標成已讀取</summary>
        public bool read { get; set; }

        /// <summary>加旗標</summary>
        public bool flag { get; set; }

        /// <summary>加分類</summary>
        public bool tag { get; set; }

        /// <summary>加哪一種分類的代號</summary>
        [StringLength(20)]
        public string? color { get; set; }

        /// <summary>刪除</summary>
        public bool delete { get; set; }

        /// <summary>同時套用到現在符合的信</summary>
        public bool now { get; set; }
    }

    /// <summary>存草稿、寄出時送來的</summary>
    public class SendInput
    {
        /// <summary>哪一份草稿；新開的還沒存過是空的</summary>
        [StringLength(64)]
        public string? id { get; set; }

        /// <summary>新開的是怎麼開的：new、reply、all、forward</summary>
        [StringLength(20)]
        public string? kind { get; set; }

        /// <summary>新開的回覆、轉寄的是哪一封</summary>
        [StringLength(64)]
        public string? source { get; set; }

        /// <summary>轉寄新開的、還沒存過時移除的原信附件，編號用空白分開</summary>
        [StringLength(4000)]
        public string? skip { get; set; }

        /// <summary>收件者，好幾個用逗號分開</summary>
        [StringLength(4000)]
        public string? to { get; set; }

        /// <summary>副本，好幾個用逗號分開</summary>
        [StringLength(4000)]
        public string? cc { get; set; }

        /// <summary>密件副本，好幾個用逗號分開</summary>
        [StringLength(4000)]
        public string? bcc { get; set; }

        /// <summary>主旨</summary>
        [StringLength(255)]
        public string? subject { get; set; }

        /// <summary>內文：編輯框裡的 html（圖是 data: 網址）</summary>
        public string? body { get; set; }
    }

    /// <summary>對一封信記一筆時送來的</summary>
    public class MarkInput
    {
        /// <summary>哪一封信</summary>
        [StringLength(64)]
        public string? id { get; set; }

        /// <summary>做什麼：unread、flag、unflag、tag、untag</summary>
        [StringLength(20)]
        public string? what { get; set; }

        /// <summary>哪一種分類的代號</summary>
        [StringLength(20)]
        public string? value { get; set; }
    }

    /// <summary>搬一封信時送來的</summary>
    public class MoveInput
    {
        /// <summary>哪一封信</summary>
        [StringLength(64)]
        public string? id { get; set; }

        /// <summary>搬到哪一個信件匣的代號</summary>
        [StringLength(40)]
        public string? box { get; set; }
    }

    /// <summary>開資料夾、改名時送來的</summary>
    public class FolderInput
    {
        /// <summary>哪一個資料夾；新開的是空的</summary>
        [StringLength(64)]
        public string? id { get; set; }

        /// <summary>開子資料夾時是上一層資料夾的編號；其他是空的</summary>
        [StringLength(64)]
        public string? parent { get; set; }

        /// <summary>名稱</summary>
        [StringLength(100)]
        public string? name { get; set; }
    }

    #endregion
}

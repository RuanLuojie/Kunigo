using System.Text.Json;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>WebMail：讓公司人員在站台上收、寄自己公司信箱的信</summary>
public class WebMailLogic(MailStore store)
{
    /// <summary>清單一段的封數：讓清單一次拿 100 封，捲到最下面再拿下一段</summary>
    private const int Most = 100;

    /// <summary>未讀取和篩選：讓清單照選的那一項多加一個條件；分類的代號不在這裡，直接比分類</summary>
    private static readonly Dictionary<string, PageQuery.Term> Picks = new()
    {
        ["unread"] = new() { field = nameof(vw_mail.state), value = "unread" },
        ["flag"] = new() { field = nameof(vw_mail.flag), value = "flag" },
        ["file"] = new() { field = nameof(vw_mail.attached), value = "attached" },
    };

    /// <summary>哪一種列：讓每一次查 vw_mail 只拿要的那一種；信是收到的、寄出的、草稿三種</summary>
    private static readonly Dictionary<string, PageQuery.Term> Only = new()
    {
        ["letter"] = new() { field = nameof(vw_mail.type), how = "in", value = "received sent draft" },
        ["box"] = new() { field = nameof(vw_mail.type), value = "box" },
        ["file"] = new() { field = nameof(vw_mail.type), value = "file" },
        ["rule"] = new() { field = nameof(vw_mail.type), value = "rule" },
        ["signature"] = new() { field = nameof(vw_mail.type), value = "signature" },
        ["tag"] = new() { field = nameof(vw_mail.type), value = "tag" },
        ["person"] = new() { field = nameof(vw_mail.type), value = "person" },
        ["menu"] = new() { field = nameof(vw_mail.type), how = "in", value = "letter_tag letter_box" },
        ["compose"] = new() { field = nameof(vw_mail.type), value = "compose" },
    };

    /// <summary>排序的欄：讓清單照對方、主旨排，其他照日期</summary>
    private static readonly Dictionary<string, string> Sorts = new() { ["who"] = nameof(vw_mail.who_text), ["subject"] = nameof(vw_mail.subject) };

    #region 讀

    /// <summary>現在看的信件匣：給左邊那一欄和清單上面現在看的那一個；刪掉的資料夾是刪除的郵件</summary>
    public vw_mail OpenBox(string? box) =>
        store.QueryMailItem([Only["box"], new PageQuery.Term { field = nameof(vw_mail.box), value = store.QueryBoxNow(string.Concat(box)) }])!;

    /// <summary>信件匣：給左邊那一欄固定的信件匣和自己開的資料夾，收起來的資料夾底下的不列</summary>
    public List<vw_mail> OpenBoxes(IReadOnlyList<string> shut) =>
        store.QueryMailItems(new PageQuery.Search
        {
            terms = [Only["box"], .. shut.Select(one => new PageQuery.Term { field = nameof(vw_mail.trail), how = "lacks", value = one })],
            take = 500,
        }).rows;

    /// <summary>未讀數：給功能選單上 WebMail 右邊的收件匣未讀封數，沒有未讀是空字串</summary>
    public string OpenUnread() =>
        string.Concat(store.QueryMailItem([Only["box"], new PageQuery.Term { field = nameof(vw_mail.box), value = "inbox" }])?.count_text);

    /// <summary>信件清單：給中間一個信件匣裡對得上搜尋和篩選的一段信</summary>
    public PageQuery.Found<vw_mail> OpenList(string? box, string? find, string? only, string? scope, string? sort, string? desc, int skip, int take)
    {
        var terms = new List<PageQuery.Term> { Only["letter"], new() { field = nameof(vw_mail.find_text), how = "has", value = string.Concat(find).Trim() } };

        if (scope != "all")
        {
            terms.Add(new PageQuery.Term { field = nameof(vw_mail.box), value = string.Concat(box) });
        }

        if (!string.IsNullOrEmpty(only))
        {
            terms.Add(Picks.GetValueOrDefault(only, new PageQuery.Term { field = nameof(vw_mail.tag), how = "has", value = only }));
        }

        return store.QueryMailItems(new PageQuery.Search
        {
            terms = terms,
            sort = Sorts.GetValueOrDefault(string.Concat(sort), nameof(vw_mail.created_at)),
            desc = desc != "0",
            skip = Math.Max(skip, 0),
            take = Math.Max(take, Most),
        });
    }

    /// <summary>沒有信時的字：給清單一封也沒有時寫的那一句，有信是空字串</summary>
    public string OpenBlank(int total, string? box, string? find, string? only, string? scope) =>
        total > 0 ? string.Empty : store.QueryBlankText(box, find, only, scope);

    /// <summary>看信：給右邊一封信，收到沒看過的記一筆看過了（剛對它做了事、重新畫時不記）</summary>
    public vw_mail? OpenLetter(Guid? id, string? stay)
    {
        if (stay != "1")
        {
            store.InsertReadList(id, null);
        }

        return store.QueryMailItem([Only["letter"], new PageQuery.Term { field = nameof(vw_mail.id), value = string.Concat(id) }]);
    }

    /// <summary>分類：給清單的篩選和規則表單每一種分類</summary>
    public List<vw_mail> OpenTags() =>
        store.QueryMailItems(new PageQuery.Search { terms = [Only["tag"]], take = 500 }).rows;

    /// <summary>信的選單：給一封信的「⋯」能加的分類和能搬去的信件匣</summary>
    public List<vw_mail> OpenMenu(Guid? id) =>
        store.QueryMailItems(new PageQuery.Search { terms = [Only["menu"], new PageQuery.Term { field = nameof(vw_mail.mail_id), value = string.Concat(id) }], take = 1000 }).rows;

    /// <summary>能搬去的信件匣：給勾了好幾封時的「移動到」，現在看的那一個不列；看所有信件匣時每一個都列</summary>
    public List<vw_mail> OpenPlaces(string? box) =>
        store.QueryMailItems(new PageQuery.Search
        {
            terms =
            [
                Only["box"],
                new PageQuery.Term { field = nameof(vw_mail.movable), value = "true" },
                new PageQuery.Term { field = nameof(vw_mail.box), how = "not", value = string.Concat(box) },
            ],
            take = 500,
        }).rows;

    /// <summary>寫信：給右邊寫信的表單，帶好新寫、回覆、全部回覆、轉寄、打開草稿的值；新開的第一次存時才開成草稿</summary>
    public vw_mail? OpenWrite(string? kind, Guid? id) =>
        store.QueryMailItem(
        [
            Only["compose"],
            new PageQuery.Term { field = nameof(vw_mail.kind), value = string.Concat(kind) },
            id == null ? new PageQuery.Term { field = nameof(vw_mail.kind), value = "new" } : new PageQuery.Term { field = nameof(vw_mail.mail_id), value = string.Concat(id) },
        ]);

    /// <summary>信箱建議：給收件者和規則那幾格的建議，公司人員在前，往來過的信箱在後</summary>
    public List<vw_mail> OpenPeople() =>
        store.QueryMailItems(new PageQuery.Search { terms = [Only["person"]], take = 2000 }).rows;

    /// <summary>附件列：給一封信、一份草稿的附件那一列</summary>
    public List<vw_mail> OpenFiles(Guid? id) =>
        store.QueryMailItems(new PageQuery.Search { terms = [Only["file"], new PageQuery.Term { field = nameof(vw_mail.file_id), value = string.Concat(id) }], take = 500 }).rows;

    /// <summary>下載附件：給一個附件的檔名、種類、內容</summary>
    public vw_mail? OpenFile(Guid? id) =>
        store.QueryMailItem([Only["file"], new PageQuery.Term { field = nameof(vw_mail.id), value = string.Concat(id) }]);

    /// <summary>簽名：給設定裡現在的簽名，還沒設是空的</summary>
    public vw_mail? OpenSignature() =>
        store.QueryMailItem([Only["signature"]]);

    /// <summary>規則：給設定裡每一條收信規則，照建立的順序</summary>
    public List<vw_mail> OpenRules() =>
        store.QueryMailItems(new PageQuery.Search { terms = [Only["rule"]], take = 500 }).rows;

    /// <summary>規則表單：給編輯的那一條現在的條件和動作，新增的是空的</summary>
    public vw_mail OpenRule(string? open) =>
        store.QueryMailItem([Only["rule"], new PageQuery.Term { field = nameof(vw_mail.id), value = string.Concat(open) }]) ?? new vw_mail();

    /// <summary>從信建立規則：給新增規則的表單帶好這封信的寄件者；不是從信打開的是空的</summary>
    public vw_mail? OpenRuleFrom(Guid? id) =>
        store.QueryMailItem([Only["letter"], new PageQuery.Term { field = nameof(vw_mail.id), value = string.Concat(id) }]) is { } letter
            ? new vw_mail { when_sender = letter.address_text, rule_terms = letter.rule_terms }
            : null;

    /// <summary>規則的選項：給規則表單能移去的信件匣和能加的分類</summary>
    public List<vw_mail> OpenRuleMenu() =>
        [
            .. store.QueryMailItems(new PageQuery.Search { terms = [Only["box"], new PageQuery.Term { field = nameof(vw_mail.movable), value = "true" }], take = 500 }).rows,
            .. OpenTags(),
        ];

    /// <summary>符合幾封：給打開的規則表單現在符合的封數</summary>
    public int CountTerms(string? terms) =>
        store.QueryRuleCount(terms);

    /// <summary>符合幾封：給改到一半的規則表單照格子裡的條件算現在符合的封數</summary>
    public int CountRule(vw_mail rule) =>
        store.QueryRuleCount(JsonSerializer.Serialize(new { sender = rule.when_sender, recipient = rule.when_recipient, subject = rule.when_subject, body = rule.when_body, without = rule.when_without, attachment = rule.when_attachment == true }));

    #endregion

    #region 寫

    /// <summary>存草稿：讓寫到一半的信留在草稿，回覆、轉寄的指著原信，轉寄的帶著原信的附件，移除的附件拿掉</summary>
    public PageData.Answer Save(mail letter, string? kind, string? skip, int accountId, string mailbox)
    {
        letter.type = "draft";
        letter.sender = mailbox;
        letter.attachments = JsonSerializer.Serialize(new { kind, skip = string.Concat(skip).Split(' ', StringSplitOptions.RemoveEmptyEntries) });
        letter.account_id = accountId;
        store.InsertMailList([letter]);

        return PageData.Answer.Success("已存到草稿", letter.id.ToString());
    }

    /// <summary>寄出：讓公司人員把一份草稿排進去寄，Kunigo.MailJob 照寄件服務的順序寄</summary>
    public PageData.Answer Send(mail letter, int accountId, string mailbox)
    {
        letter.type = "mail";
        letter.mail_id = letter.id == Guid.Empty ? null : letter.id;
        letter.id = Guid.Empty;
        letter.sender = mailbox;
        letter.account_id = accountId;
        store.InsertMailList([letter]);

        return PageData.Answer.Success("已排進寄件備份 " + letter.subject, letter.id.ToString(), letter.subject);
    }

    /// <summary>捨棄草稿：讓公司人員把不要的草稿連附件一起刪掉</summary>
    public PageData.Answer Drop(Guid id)
    {
        store.DeleteMailList([id]);

        return PageData.Answer.Success("已捨棄草稿");
    }

    /// <summary>加附件：讓公司人員在草稿上加一個檔，合計最多 20MB</summary>
    public PageData.Answer Attach(Guid? id, string name, string kind, byte[] content, int accountId)
    {
        var file = string.Concat(Path.GetFileName(name).Take(255));
        store.InsertMailList([new mail
        {
            type = "file",
            mail_id = id,
            subject = file,
            attachments = JsonSerializer.Serialize(new[] { new Dictionary<string, string> { ["filename"] = file, ["content"] = Convert.ToBase64String(content), ["content_type"] = kind } }),
            account_id = accountId,
        }]);

        return PageData.Answer.Success("已加上 " + file);
    }

    /// <summary>標成已讀取：讓公司人員把收到的信標成看過，有一封不行就都不做</summary>
    public PageData.Answer MarkRead(IReadOnlyList<Guid> ids, int accountId)
    {
        store.InsertMailList([.. ids.Select(id => new mail { type = "read", mail_id = id, account_id = accountId })]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>標成未讀取：讓公司人員把一封收到的信標回沒看過</summary>
    public PageData.Answer MarkUnread(Guid? id, int accountId)
    {
        store.InsertMailList([new mail { type = "unread", mail_id = id, account_id = accountId }]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>加上旗標：讓公司人員標出要再處理的信</summary>
    public PageData.Answer MarkFlag(Guid? id, int accountId)
    {
        store.InsertMailList([new mail { type = "flag", mail_id = id, account_id = accountId }]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>拿掉旗標：讓公司人員拿掉處理完的信的旗標</summary>
    public PageData.Answer MarkUnflag(Guid? id, int accountId)
    {
        store.InsertMailList([new mail { type = "unflag", mail_id = id, account_id = accountId }]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>加上分類：讓公司人員給一封信加上一種顏色分類</summary>
    public PageData.Answer MarkTag(Guid? id, string? value, int accountId)
    {
        store.InsertMailList([new mail { type = "tag", mail_id = id, outcome = value, account_id = accountId }]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>拿掉分類：讓公司人員拿掉一封信的一種顏色分類</summary>
    public PageData.Answer MarkUntag(Guid? id, string? value, int accountId)
    {
        store.InsertMailList([new mail { type = "untag", mail_id = id, outcome = value, account_id = accountId }]);

        return PageData.Answer.Success("已記下");
    }

    /// <summary>移動到：讓公司人員把信搬到選的信件匣，有一封不行就都不搬</summary>
    public PageData.Answer Move(IReadOnlyList<Guid> ids, string? box, int accountId)
    {
        store.InsertMailList([.. ids.Select(id => new mail { type = "move", mail_id = id, box = box, account_id = accountId })]);

        return PageData.Answer.Success("已移動");
    }

    /// <summary>刪除：讓公司人員把信搬到刪除的郵件，已經在那裡的刪到哪裡都看不到，草稿連附件一起刪掉；有一封不行就都不做</summary>
    public PageData.Answer MoveDeleted(IReadOnlyList<Guid> ids, IReadOnlyList<Guid> gone)
    {
        store.DeleteLetterList(ids, gone);

        return PageData.Answer.Success("已刪除");
    }

    /// <summary>垃圾郵件：讓公司人員把一封信搬到垃圾郵件</summary>
    public PageData.Answer MoveJunk(Guid? id, int accountId)
    {
        store.InsertMailList([new mail { type = "move", mail_id = id, box = "junk", account_id = accountId }]);

        return PageData.Answer.Success("已移動");
    }

    /// <summary>不是垃圾郵件：讓公司人員把一封信搬回收件匣</summary>
    public PageData.Answer MoveInbox(Guid? id, int accountId)
    {
        store.InsertMailList([new mail { type = "move", mail_id = id, box = "inbox", account_id = accountId }]);

        return PageData.Answer.Success("已移動");
    }

    /// <summary>全部標成已讀取：讓公司人員把一個信件匣裡還沒看過的信都標成看過</summary>
    public PageData.Answer ReadAll(string? box)
    {
        store.InsertReadList(null, box);

        return PageData.Answer.Success("已全部標成已讀取");
    }

    /// <summary>存簽名：讓公司人員寫信時自動接上自己的簽名，一個人一份</summary>
    public PageData.Answer SaveSignature(mail signature, int accountId)
    {
        signature.type = "signature";
        signature.account_id = accountId;
        store.InsertMailList([signature]);

        return PageData.Answer.Success("已儲存");
    }

    /// <summary>存規則：讓收到的信照公司人員定的條件自動整理，勾了同時套用的對現在符合的信做一次</summary>
    public PageData.Answer SaveRule(vw_mail row, bool now, int accountId)
    {
        var rule = new mail
        {
            id = row.id.GetValueOrDefault(),
            type = "rule",
            headers = JsonSerializer.Serialize(new
            {
                when = new { sender = row.when_sender, recipient = row.when_recipient, subject = row.when_subject, body = row.when_body, without = row.when_without, attachment = row.when_attachment == true },
                then = new { move = row.then_move == true ? string.Concat(row.box) : null, read = row.then_read == true, flag = row.then_flag == true, tag = row.then_tag == true ? string.Concat(row.tag) : null, delete = row.then_delete == true },
            }),
            account_id = accountId,
        };
        store.InsertMailList([rule]);

        var done = now ? "，套用到 " + store.InsertRuleApply(rule.id) + " 封信" : string.Empty;

        return PageData.Answer.Success("已存好規則" + done, rule.id.ToString());
    }

    /// <summary>刪除規則：讓公司人員拿掉不要的收信規則</summary>
    public PageData.Answer DropRule(Guid id)
    {
        store.DeleteMailList([id]);

        return PageData.Answer.Success("已刪除規則");
    }

    /// <summary>資料夾：讓公司人員開資料夾、子資料夾，或把自己開的資料夾改名</summary>
    public PageData.Answer SaveFolder(mail folder, int accountId)
    {
        folder.type = "folder";
        folder.account_id = accountId;
        store.InsertMailList([folder]);

        return PageData.Answer.Success("已存好 " + folder.subject, folder.id.ToString(), folder.subject);
    }

    /// <summary>刪除資料夾：讓公司人員刪掉自己開的資料夾，子資料夾一起刪，裡面的信算在刪除的郵件</summary>
    public PageData.Answer DropFolder(Guid id)
    {
        store.DeleteMailList([id]);

        return PageData.Answer.Success("已刪除資料夾");
    }

    #endregion
}

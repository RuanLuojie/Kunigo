using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;
using Models.Shared;

namespace Kunigo.Areas.Saas.Service;

/// <summary>WebMail：把 WebMail 送來的值換成 Logic 要的形狀，結果交回給公司人員</summary>
public class WebMailService(WebMailLogic logic)
{
    /// <summary>現在看的信件匣：給左邊那一欄現在看的那一個</summary>
    public vw_mail LoadBox(string? box) =>
        logic.OpenBox(box);

    /// <summary>信件匣：把收起來的資料夾編號拆開，換回左邊那一欄的每一個</summary>
    public List<vw_mail> LoadBoxes(string? shut) =>
        logic.OpenBoxes(string.Concat(shut).Split(' ', StringSplitOptions.RemoveEmptyEntries));

    /// <summary>未讀數：給功能選單上 WebMail 右邊的收件匣未讀封數</summary>
    public string LoadUnread() =>
        logic.OpenUnread();

    /// <summary>信件清單：給中間的清單</summary>
    public PageQuery.Found<vw_mail> LoadList(string? box, string? find, string? only, string? scope, string? sort, string? desc, int skip, int take) =>
        logic.OpenList(box, find, only, scope, sort, desc, skip, take);

    /// <summary>沒有信時的字：給中間的清單</summary>
    public string LoadBlank(int total, string? box, string? find, string? only, string? scope) =>
        logic.OpenBlank(total, box, find, only, scope);

    /// <summary>看信：給右邊的一封信</summary>
    public vw_mail? LoadLetter(Guid? id, string? stay) =>
        logic.OpenLetter(id, stay);

    /// <summary>信的選單：給一封信的分類和能搬去的信件匣</summary>
    public List<vw_mail> LoadMenu(Guid? id) =>
        logic.OpenMenu(id);

    /// <summary>分類：把每一種分類交給畫面</summary>
    public List<vw_mail> LoadTags() =>
        logic.OpenTags();

    /// <summary>寫信：給右邊寫信的表單</summary>
    public vw_mail? LoadWrite(string? kind, Guid? id) =>
        logic.OpenWrite(kind, id);

    /// <summary>信箱建議：給收件者和規則那幾格</summary>
    public List<vw_mail> LoadPeople() =>
        logic.OpenPeople();

    /// <summary>附件列：給附件那一列</summary>
    public List<vw_mail> LoadFiles(Guid? id) =>
        logic.OpenFiles(id);

    /// <summary>下載附件：給一個附件的檔名、種類、內容</summary>
    public vw_mail? LoadFile(Guid? id) =>
        logic.OpenFile(id);

    /// <summary>簽名：給設定裡現在的簽名</summary>
    public vw_mail? LoadSignature() =>
        logic.OpenSignature();

    /// <summary>規則：給設定裡的每一條規則</summary>
    public List<vw_mail> LoadRules() =>
        logic.OpenRules();

    /// <summary>規則表單：給編輯的那一條，新增的是空的</summary>
    public vw_mail LoadRule(string? open) =>
        logic.OpenRule(open);

    /// <summary>從信建立規則：給帶好寄件者的新增表單</summary>
    public vw_mail? LoadRuleFrom(Guid? id) =>
        logic.OpenRuleFrom(id);

    /// <summary>規則的選項：給規則表單的信件匣和分類</summary>
    public List<vw_mail> LoadRuleMenu() =>
        logic.OpenRuleMenu();

    /// <summary>符合幾封：給打開的規則表單</summary>
    public int LoadTermCount(string? terms) =>
        logic.CountTerms(terms);

    /// <summary>符合幾封：給改到一半的規則表單</summary>
    public int LoadRuleCount(vw_mail rule) =>
        logic.CountRule(rule);

    /// <summary>存簽名：把簽名交給 Logic 存</summary>
    public PageData.Answer LoadSigned(mail signature, int accountId) =>
        logic.SaveSignature(signature, accountId);

    /// <summary>存規則：把規則交給 Logic 存，勾了同時套用的一起做</summary>
    public PageData.Answer LoadRuled(vw_mail rule, bool now, int accountId) =>
        logic.SaveRule(rule, now, accountId);

    /// <summary>刪除規則：把要刪的規則交給 Logic</summary>
    public PageData.Answer LoadUnruled(Guid id) =>
        logic.DropRule(id);

    /// <summary>全部標成已讀取：把信件匣交給 Logic 標成看過</summary>
    public PageData.Answer LoadReadAll(string? box) =>
        logic.ReadAll(box);

    /// <summary>存草稿：把表單上的字交給 Logic 存進草稿</summary>
    public PageData.Answer LoadSaved(mail letter, string? kind, string? skip, int accountId, string mailbox) =>
        logic.Save(letter, kind, skip, accountId, mailbox);

    /// <summary>寄出：把草稿交給 Logic 排進去寄</summary>
    public PageData.Answer LoadSent(mail letter, int accountId, string mailbox) =>
        logic.Send(letter, accountId, mailbox);

    /// <summary>捨棄草稿：把要捨棄的草稿交給 Logic</summary>
    public PageData.Answer LoadDropped(Guid id) =>
        logic.Drop(id);

    /// <summary>加附件：把上傳的檔讀成位元組交給 Logic</summary>
    public PageData.Answer LoadAttached(Guid? id, IFormFile file, int accountId)
    {
        using var held = new MemoryStream();
        file.CopyTo(held);

        return logic.Attach(id, file.FileName, string.Concat(file.ContentType), held.ToArray(), accountId);
    }

    /// <summary>標成已讀取：把收到的信交給 Logic 標成看過</summary>
    public PageData.Answer LoadMarked(IReadOnlyList<Guid> ids, int accountId) =>
        logic.MarkRead(ids, accountId);

    /// <summary>標成未讀取：把一封收到的信交給 Logic 標回沒看過</summary>
    public PageData.Answer LoadUnmarked(Guid? id, int accountId) =>
        logic.MarkUnread(id, accountId);

    /// <summary>加上旗標：把一封信交給 Logic 加上旗標</summary>
    public PageData.Answer LoadFlagged(Guid? id, int accountId) =>
        logic.MarkFlag(id, accountId);

    /// <summary>拿掉旗標：把一封信交給 Logic 拿掉旗標</summary>
    public PageData.Answer LoadUnflagged(Guid? id, int accountId) =>
        logic.MarkUnflag(id, accountId);

    /// <summary>加上分類：把一封信和分類交給 Logic 加上</summary>
    public PageData.Answer LoadTagged(Guid? id, string? value, int accountId) =>
        logic.MarkTag(id, value, accountId);

    /// <summary>拿掉分類：把一封信和分類交給 Logic 拿掉</summary>
    public PageData.Answer LoadUntagged(Guid? id, string? value, int accountId) =>
        logic.MarkUntag(id, value, accountId);

    /// <summary>能搬去的信件匣：從 Logic 拿勾了好幾封時選得到的信件匣</summary>
    public List<vw_mail> LoadPlaces(string? box) =>
        logic.OpenPlaces(box);

    /// <summary>移動到：把信和信件匣交給 Logic 搬過去</summary>
    public PageData.Answer LoadMoved(IReadOnlyList<Guid> ids, string? box, int accountId) =>
        logic.Move(ids, box, accountId);

    /// <summary>刪除：把信交給 Logic 搬到刪除的郵件或永久刪除</summary>
    public PageData.Answer LoadDeleted(IReadOnlyList<Guid> ids, IReadOnlyList<Guid> gone) =>
        logic.MoveDeleted(ids, gone);

    /// <summary>垃圾郵件：把一封信交給 Logic 搬到垃圾郵件</summary>
    public PageData.Answer LoadJunked(Guid? id, int accountId) =>
        logic.MoveJunk(id, accountId);

    /// <summary>不是垃圾郵件：把一封信交給 Logic 搬回收件匣</summary>
    public PageData.Answer LoadUnjunked(Guid? id, int accountId) =>
        logic.MoveInbox(id, accountId);

    /// <summary>資料夾：把要開、要改名的資料夾交給 Logic</summary>
    public PageData.Answer LoadFolder(mail folder, int accountId) =>
        logic.SaveFolder(folder, accountId);

    /// <summary>刪除資料夾：把要刪的資料夾交給 Logic</summary>
    public PageData.Answer LoadUnfolder(Guid id) =>
        logic.DropFolder(id);
}

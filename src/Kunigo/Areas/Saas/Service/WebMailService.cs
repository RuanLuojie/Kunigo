using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>WebMail：把入口收到的值換成 Logic 要的形狀交過去，結果原樣交回</summary>
public class WebMailService(WebMailLogic logic)
{
    /// <summary>左邊那一欄</summary>
    /// <param name="box">現在看哪一個信件匣</param>
    /// <param name="shut">收起來的資料夾的編號，用空白隔開</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public WebMailLogic.Boxes LoadBoxes(string? box, string? shut, string mailbox) =>
        logic.OpenBoxes(box, shut, mailbox);

    /// <summary>收件匣幾封未讀；沒有未讀是空字串</summary>
    public string LoadUnread() =>
        logic.OpenUnread();

    /// <summary>中間的清單</summary>
    /// <param name="input">哪一個信件匣、搜尋的字、篩選、排序、右邊正在看哪一封</param>
    public WebMailLogic.LetterList LoadList(WebMailLogic.ListInput input) =>
        logic.OpenList(input);

    /// <summary>右邊看一封信</summary>
    /// <param name="id">哪一封；空的是還沒選</param>
    /// <param name="stay">1 是重新畫同一封：不記看過了</param>
    /// <param name="accountId">登入的帳號編號</param>
    public WebMailLogic.Letter LoadLetter(string? id, string? stay, int accountId) =>
        logic.OpenLetter(id, stay, accountId);

    /// <summary>右邊寫信的表單</summary>
    /// <param name="input">怎麼開、哪一份草稿或原信是哪一封</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public WebMailLogic.LetterForm LoadWrite(WebMailLogic.WriteInput input, int accountId, string mailbox) =>
        logic.OpenWrite(input, accountId, mailbox);

    /// <summary>一份草稿、一封信的附件那一列</summary>
    /// <param name="id">哪一份草稿、哪一封信</param>
    public WebMailLogic.FileList LoadFiles(string? id) =>
        logic.OpenFiles(id);

    /// <summary>下載一個附件</summary>
    /// <param name="id">哪一個附件</param>
    public WebMailLogic.FileData? LoadFile(string? id) =>
        logic.OpenFile(id);

    /// <summary>右邊的設定：簽名和規則；從一封信打開的停在規則、表單帶好寄件者</summary>
    /// <param name="from">從哪一封收到的信打開；空的是從齒輪打開</param>
    public WebMailLogic.Settings LoadSettings(string? from) =>
        logic.OpenSettings(from);

    /// <summary>設定的規則那一塊：每一條規則和開著的表單</summary>
    /// <param name="open">表單開在哪裡：new 是新增，規則的編號是編輯那一條；空的是收起來</param>
    public WebMailLogic.Rules LoadRules(string? open) =>
        logic.OpenRules(open, null);

    /// <summary>照規則表單上的條件，現在符合的有幾封</summary>
    /// <param name="input">表單上的條件</param>
    public int LoadRuleCount(WebMailLogic.RuleInput input) =>
        logic.CountRule(input);

    /// <summary>存簽名</summary>
    /// <param name="input">簽名</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadSigned(WebMailLogic.SignatureInput input, int accountId) =>
        logic.SaveSignature(input, accountId);

    /// <summary>建立一條收信規則，或存一條規則的修改；勾了同時套用的，對現在符合的信做一次</summary>
    /// <param name="input">哪一條、每個條件、勾了的動作、要不要同時套用</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadRuled(WebMailLogic.RuleInput input, int accountId) =>
        logic.SaveRule(input, accountId);

    /// <summary>刪除一條收信規則</summary>
    /// <param name="id">哪一條</param>
    public PageData.Answer LoadUnruled(string? id) =>
        logic.DropRule(id);

    /// <summary>把一個信件匣裡的信全部標成已讀取</summary>
    /// <param name="box">哪一個信件匣的代號</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadReadAll(string? box, int accountId) =>
        logic.ReadAll(box, accountId);

    /// <summary>存草稿：新開的表單第一次存時才開這份草稿</summary>
    /// <param name="input">哪一份草稿（新開的是空的）、怎麼開、原信、收件人、主旨、內文</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public PageData.Answer LoadSaved(WebMailLogic.SendInput input, int accountId, string mailbox) =>
        logic.Save(input, accountId, mailbox);

    /// <summary>寄出一份草稿</summary>
    /// <param name="input">哪一份草稿、收件人、主旨、內文</param>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="mailbox">登入那一位的公司信箱</param>
    public PageData.Answer LoadSent(WebMailLogic.SendInput input, int accountId, string mailbox) =>
        logic.Send(input, accountId, mailbox);

    /// <summary>捨棄一份草稿</summary>
    /// <param name="id">哪一份草稿</param>
    public PageData.Answer LoadDropped(string? id) =>
        logic.Drop(id);

    /// <summary>在草稿上加一個附件：上傳的檔讀成位元組</summary>
    /// <param name="id">哪一份草稿</param>
    /// <param name="file">上傳的檔</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadAttached(string? id, IFormFile file, int accountId)
    {
        using var held = new MemoryStream();
        file.CopyTo(held);

        return logic.Attach(id, file.FileName, string.Concat(file.ContentType), held.ToArray(), accountId);
    }

    /// <summary>從草稿拿掉一個附件</summary>
    /// <param name="id">哪一個附件</param>
    public PageData.Answer LoadDetached(string? id) =>
        logic.Detach(id);

    /// <summary>對一封信記一筆：標成已讀取、未讀取、旗標、分類</summary>
    /// <param name="input">哪一封、做什麼、哪一種分類</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadMarked(WebMailLogic.MarkInput input, int accountId) =>
        logic.Mark(input, accountId);

    /// <summary>把一封信搬到一個信件匣</summary>
    /// <param name="input">哪一封、搬到哪裡</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadMoved(WebMailLogic.MoveInput input, int accountId) =>
        logic.Move(input, accountId);

    /// <summary>開一個資料夾、子資料夾，或改名</summary>
    /// <param name="input">哪一個資料夾、名稱、上一層資料夾</param>
    /// <param name="accountId">登入的帳號編號</param>
    public PageData.Answer LoadFolder(WebMailLogic.FolderInput input, int accountId) =>
        logic.SaveFolder(input, accountId);

    /// <summary>刪除一個自己開的資料夾</summary>
    /// <param name="id">哪一個資料夾</param>
    public PageData.Answer LoadUnfolder(string? id) =>
        logic.DropFolder(id);
}

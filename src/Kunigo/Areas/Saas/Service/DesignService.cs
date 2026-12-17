using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>Design：把入口收到的值換成 Logic 要的形狀（上傳的檔讀成位元組），結果原樣交回</summary>
public class DesignService(DesignLogic logic)
{
    /// <summary>打開；網址不能用是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public DesignLogic.Page? LoadPage(DesignLogic.Sent sent, string staffNo) =>
        logic.Open(sent, staffNo);

    /// <summary>版本和確認；網址不能用是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="file">檔案從哪裡下載：那一支的網址</param>
    public DesignLogic.Top? LoadTop(DesignLogic.Sent sent, string staffNo, string file) =>
        logic.OpenTop(sent, staffNo, file);

    /// <summary>每一則留言；網址不能用是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="file">檔案從哪裡下載：那一支的網址</param>
    public DesignLogic.Notes? LoadNotes(DesignLogic.Sent sent, string staffNo, string file) =>
        logic.OpenNotes(sent, staffNo, file);

    /// <summary>樣品裡的一個檔</summary>
    /// <param name="code">誰在看的代號</param>
    /// <param name="no">第幾版</param>
    /// <param name="path">樣品裡的路徑</param>
    /// <param name="page">是不是當一頁看</param>
    /// <param name="root">樣品的檔從哪裡拿：那一支的網址</param>
    public DesignLogic.Piece LoadSite(string code, int no, string path, bool page, string root) =>
        logic.OpenSite(code, no, path, page, root);

    /// <summary>下載一個檔；看不到的是空的</summary>
    /// <param name="sent">誰在看哪一個案件</param>
    /// <param name="id">那個檔的編號</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PmLogic.Upload? LoadFile(DesignLogic.Sent sent, string id, string staffNo) =>
        logic.File(sent, id, staffNo);

    /// <summary>寫一則留言、回覆、修改</summary>
    /// <param name="sent">誰在看哪一個案件、寫什麼、寫在哪裡</param>
    /// <param name="files">附的檔</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> LoadWritten(DesignLogic.Sent sent, IReadOnlyList<IFormFile> files, string staffNo, CancellationToken cancellationToken) =>
        logic.Write(sent, await PmService.Read(files, cancellationToken), staffNo);

    /// <summary>刪除自己寫的一則，或復原</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    /// <param name="type">drop 是刪除，back 是復原</param>
    public PageData.Answer LoadDropped(DesignLogic.Sent sent, string staffNo, string type) =>
        logic.Drop(sent, staffNo, type);

    /// <summary>標改好了，或標回還沒改好</summary>
    /// <param name="sent">誰在看哪一個案件、哪一則、標成哪一種</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PageData.Answer LoadDone(DesignLogic.Sent sent, string staffNo) =>
        logic.Done(sent, staffNo);

    /// <summary>確認這一版，或取消確認</summary>
    /// <param name="sent">誰在看哪一個案件、確認第幾版、誰確認的</param>
    /// <param name="staffNo">公司的人的 AD；不是公司的人是空字串</param>
    public PageData.Answer LoadAgreed(DesignLogic.Sent sent, string staffNo) =>
        logic.Agree(sent, staffNo);
}

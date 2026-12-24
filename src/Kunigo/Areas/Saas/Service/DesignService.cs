using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>樣品確認的轉接：把畫面送來的值（含上傳的檔）整理給 Logic，結果交回畫面</summary>
public class DesignService(DesignLogic logic)
{
    /// <summary>打開樣品確認：客戶用網址上的代號、公司的人從案件進來</summary>
    public vw_design? LoadEntered(string? key, int? id, string employeeNo, int accountId) =>
        logic.Enter(key, id, employeeNo, accountId);

    /// <summary>誰在看：代號是哪一個案件的、是客戶還是公司的人</summary>
    public vw_design? LoadSeat(string? key) =>
        logic.OpenSeat(key);

    /// <summary>這個案件：看的人看得到的案件</summary>
    public vw_pm? LoadReview(vw_design? seat) =>
        logic.OpenReview(seat);

    /// <summary>看樣品的代號：中間那一格拿樣品的檔用</summary>
    public string? LoadFrame(vw_design seat) =>
        logic.OpenFrame(seat);

    /// <summary>看不看得到報價單：客戶看得到，公司的人要有報價的權限</summary>
    public bool LoadPriced(vw_design? seat) =>
        logic.Priced(seat);

    /// <summary>公司：報價單上的公司名稱、多久沒有人操作就登出</summary>
    public vw_brand LoadBrand() =>
        logic.OpenBrand();

    /// <summary>每一版：看的人看得到的每一版樣品</summary>
    public List<vw_pm> LoadVersions(vw_design? seat) =>
        logic.OpenVersions(seat);

    /// <summary>每一版的頁面：每一頁跟上一版比，寫出有改的、新的</summary>
    public List<List<DesignBundle.Page>> LoadPages(IReadOnlyList<vw_pm> versions) =>
        logic.OpenPages(versions);

    /// <summary>還沒看過的：最新那一版客戶還沒看過的每一頁</summary>
    public string LoadUnseen(vw_design seat, IReadOnlyList<DesignBundle.Page> newest) =>
        logic.Unseen(seat, newest);

    /// <summary>現在怎樣：客戶確認到哪一版、還有幾則沒改好</summary>
    public vw_design? LoadBook(vw_design? seat) =>
        logic.OpenBook(seat);

    /// <summary>留言清單：每一則留言和是否已修改</summary>
    public List<vw_design> LoadNotes(vw_design seat) =>
        logic.OpenNotes(seat);

    /// <summary>回覆：每一則留言底下的討論</summary>
    public List<vw_design> LoadReplies(vw_design seat) =>
        logic.OpenReplies(seat);

    /// <summary>報價單：給客戶的那一張</summary>
    public vw_quotation? LoadSheet(long? id) =>
        logic.OpenSheet(id);

    /// <summary>要填的：客戶在申請表單要填的每一格</summary>
    public List<string> LoadAsks(long? file) =>
        logic.OpenAsks(file);

    /// <summary>送出申請：客戶同意這張報價單，案件成為訂單</summary>
    public PageData.Answer LoadApplied(string? key, quotation row) =>
        logic.Apply(key, row);

    /// <summary>樣品的檔：讓中間那一格照原樣顯示樣品</summary>
    public DesignLogic.Piece LoadSite(string code, int no, string path, bool page, string root) =>
        logic.OpenSite(code, no, path, page, root);

    /// <summary>下載附檔：讓看的人拿到留言附的檔，或不能在頁面上看的樣品</summary>
    public vw_pm? LoadFile(string? key, string id) =>
        logic.File(key, id);

    /// <summary>寫留言：客戶、公司的人指出某一頁的某個地方要怎麼改，可以附檔</summary>
    public async Task<PageData.Answer> LoadNoted(string? key, design row, IReadOnlyList<IFormFile> files, CancellationToken cancellationToken)
    {
        foreach (var file in files)
        {
            using var held = new MemoryStream();
            await file.CopyToAsync(held, cancellationToken);
            row.Inverseparent.Add(new design { name = Path.GetFileName(file.FileName), content_type = string.Concat(file.ContentType), size = (int)held.Length, content = held.ToArray() });
        }

        return logic.WriteNote(key, row);
    }

    /// <summary>回覆留言：在一則留言底下接著討論，可以附檔</summary>
    public async Task<PageData.Answer> LoadReplied(string? key, design row, IReadOnlyList<IFormFile> files, CancellationToken cancellationToken)
    {
        foreach (var file in files)
        {
            using var held = new MemoryStream();
            await file.CopyToAsync(held, cancellationToken);
            row.Inverseparent.Add(new design { name = Path.GetFileName(file.FileName), content_type = string.Concat(file.ContentType), size = (int)held.Length, content = held.ToArray() });
        }

        return logic.WriteReply(key, row);
    }

    /// <summary>修改留言：寫的人改自己寫的留言或回覆</summary>
    public PageData.Answer LoadEdited(string? key, design row) =>
        logic.Edit(key, row);

    /// <summary>刪除留言：寫的人拿掉自己寫的一則</summary>
    public PageData.Answer LoadDropped(string? key, design row) =>
        logic.Drop(key, row);

    /// <summary>復原留言：寫的人拿回剛刪除的一則</summary>
    public PageData.Answer LoadBack(string? key, design row) =>
        logic.Back(key, row);

    /// <summary>標為已修改：公司的人讓客戶知道這一則已經改好</summary>
    public PageData.Answer LoadDone(string? key, design row) =>
        logic.Done(key, row);

    /// <summary>標為待修改：公司的人收回標錯的已修改</summary>
    public PageData.Answer LoadUndone(string? key, design row) =>
        logic.Undone(key, row);

    /// <summary>確認樣品：客戶告訴公司這一版可以了</summary>
    public PageData.Answer LoadAgreed(string? key, design row) =>
        logic.Agree(key, row);

    /// <summary>取消確認：客戶收回對這一版的確認</summary>
    public PageData.Answer LoadCancelled(string? key) =>
        logic.Cancel(key);
}

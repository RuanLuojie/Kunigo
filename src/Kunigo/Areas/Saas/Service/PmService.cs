using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>案件的轉接：把畫面送來的值（含上傳的檔）整理給 Logic，結果交回畫面</summary>
public class PmService(PmLogic logic)
{
    /// <summary>案件清單：讓 PM 照查詢區的條件、表頭的排序看一頁案件</summary>
    public PageQuery.Found<vw_pm> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>案件的階段：查詢區的下拉選單要列的每一個</summary>
    public List<vw_pm> LoadStages() =>
        logic.Stages();

    /// <summary>案件紀錄：讓 PM 看誰在什麼時候對案件做了什麼</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>給客戶樣品：PM 讓客戶能用網址看樣品好了的那一版</summary>
    public PageData.Answer LoadGiven(int id, string actorNo) =>
        logic.Give(id, actorNo);

    /// <summary>客戶已確認：客戶在電話、LINE 說可以了，PM 替他記下確認</summary>
    public PageData.Answer LoadAgreed(int id, string actorNo) =>
        logic.Agree(id, actorNo);

    /// <summary>報價已給：PM 讓客戶看得到還沒給的那一張報價單</summary>
    public PageData.Answer LoadQuoted(int id, string actorNo) =>
        logic.Quote(id, actorNo);

    /// <summary>追進度：PM 在跟開發的對話裡問訂單做到哪裡</summary>
    public PageData.Answer LoadChased(int id, string actorNo) =>
        logic.Chase(id, actorNo);

    /// <summary>退回上一階段：PM 把走錯一步的案件退回前一步</summary>
    public PageData.Answer LoadBack(int id, string actorNo) =>
        logic.Back(id, actorNo);

    /// <summary>取消案件：PM 停掉這張單</summary>
    public PageData.Answer LoadCancelled(int id, string actorNo) =>
        logic.Cancel(id, actorNo);

    /// <summary>復原：PM 收回剛剛的退回、取消</summary>
    public PageData.Answer LoadRestored(int id) =>
        logic.Restore(id);

    /// <summary>停用客戶的網址：PM 讓客戶的樣品網址打不開</summary>
    public PageData.Answer LoadStopped(int id, string actorNo) =>
        logic.Stop(id, actorNo);

    /// <summary>重新產生客戶的網址：PM 換一個新網址給客戶，舊的打不開</summary>
    public PageData.Answer LoadRenewed(int id, string actorNo) =>
        logic.Renew(id, actorNo);

    /// <summary>一個案件：面板裡那幾塊看它現在怎樣</summary>
    public vw_pm? LoadCase(int id) =>
        logic.OpenCase(id);

    /// <summary>跟開發的對話：PM、開發看一個案件來回說的每一則</summary>
    public List<vw_pm> LoadChat(int id, string actorNo, int accountId) =>
        logic.OpenChat(id, actorNo, accountId);

    /// <summary>在對話說一句：PM、開發在案件的對話接一則，可以附檔</summary>
    public async Task<PageData.Answer> LoadTalked(int id, pm row, IReadOnlyList<IFormFile> files, string actorNo, CancellationToken cancellationToken)
    {
        foreach (var file in files)
        {
            using var held = new MemoryStream();
            await file.CopyToAsync(held, cancellationToken);
            row.Inverseparent.Add(new pm { name = Path.GetFileName(file.FileName), content_type = string.Concat(file.ContentType), size = (int)held.Length, content = held.ToArray() });
        }

        return logic.Talk(id, row, actorNo);
    }

    /// <summary>案件的未讀數：功能選單「案件」右邊的數字，讓人知道有幾個案件的對話還沒看</summary>
    public string LoadUnread() =>
        logic.Unread();

    /// <summary>樣品：PM、開發看一個案件的每一版樣品</summary>
    public List<vw_pm> LoadSamples(int id) =>
        logic.OpenSamples(id);

    /// <summary>客戶的網址：給客戶的那個網址裡的代號</summary>
    public string? LoadKey(int id) =>
        logic.OpenKey(id);

    /// <summary>放上樣品：開發放上一版樣品（檔案或網址）</summary>
    public async Task<PageData.Answer> LoadPut(int id, pm row, IReadOnlyList<IFormFile> files, string actorNo, CancellationToken cancellationToken)
    {
        foreach (var file in files)
        {
            using var held = new MemoryStream();
            await file.CopyToAsync(held, cancellationToken);
            row.Inverseparent.Add(new pm { name = Path.GetFileName(file.FileName), content_type = string.Concat(file.ContentType), size = (int)held.Length, content = held.ToArray() });
        }

        return logic.Put(id, row, actorNo);
    }

    /// <summary>需求問答：PM 看一個案件問過的每一次需求</summary>
    public List<vw_pm> LoadAsks(int id) =>
        logic.OpenAsks(id);

    /// <summary>能不能問：這個案件的需求現在能不能問，不能的寫出還差什麼</summary>
    public vw_pm LoadNeed(int id) =>
        logic.OpenNeed(id);

    /// <summary>問需求：PM 拿客戶問的一句話，從需求裡找出相關的原文</summary>
    public PageData.Answer LoadAsked(int id, pm row, string actorNo) =>
        logic.Ask(id, row, actorNo);

    /// <summary>報價：PM 看一個案件的每一張報價單</summary>
    public List<vw_pm> LoadQuotes(int id) =>
        logic.OpenQuotes(id);

    /// <summary>合約範本：開報價單時能選的每一份</summary>
    public List<vw_contract> LoadTemplates() =>
        logic.OpenTemplates();

    /// <summary>範本的問題：一份範本都沒有、或要選一份時寫的那一行</summary>
    public string LoadTemplateFault() =>
        logic.OpenTemplateFault();

    /// <summary>儲存報價單：PM 開一張新的，或改還沒給客戶的那一張</summary>
    public PageData.Answer LoadSheetSaved(int id, long sheet, quotation row, IReadOnlyList<PmLogic.Item> items, IReadOnlyList<PmLogic.Item> was, string actorNo) =>
        logic.SaveQuote(id, sheet, row, items, was, actorNo);

    /// <summary>刪除報價單：PM 拿掉還沒給客戶的那一張</summary>
    public PageData.Answer LoadSheetDropped(int id, long sheet) =>
        logic.DropQuote(id, sheet);

    /// <summary>下載合約：PM 拿到客戶送出申請後產生的 Word 檔</summary>
    public vw_contract? LoadContract(long sheet) =>
        logic.Contract(sheet);

    /// <summary>下載檔案：PM、開發拿到對話裡的檔或一版樣品</summary>
    public vw_pm? LoadFile(string id) =>
        logic.File(id);
}

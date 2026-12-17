using Models.Service;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>案件：把入口收到的值換成 Logic 要的形狀（上傳的檔讀成位元組），結果原樣交回</summary>
public class PmService(PmLogic logic)
{
    /// <summary>一頁資料</summary>
    /// <param name="find">條件、排序、從第幾筆拿幾筆</param>
    public PageData.Sheet<vw_pm> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public PageData.LogSheet LoadLog(PageData.LogFind find) =>
        logic.Log(find);

    /// <summary>對一張單做一件事：給客戶、客戶已確認、報價已給客戶、追進度、退回上一階段、取消這張單、停用和重新產生客戶的網址</summary>
    /// <param name="input">哪一張、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadActed(PageData.ActInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Act(input, actorNo, cancellationToken);

    /// <summary>一個案件跟開發的對話：送來字或檔案就接成一則，回每一則</summary>
    /// <param name="input">哪一張單、說的話</param>
    /// <param name="files">這一則附的檔</param>
    /// <param name="actorNo">誰說的：人員的 AD</param>
    /// <param name="accountId">誰在看：登入那一位的帳號編號</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PmLogic.Chat> LoadChat(PmLogic.ChatInput input, IReadOnlyList<IFormFile> files, string actorNo, int accountId, CancellationToken cancellationToken) =>
        logic.Talk(input, await Read(files, cancellationToken), actorNo, accountId);

    /// <summary>功能選單的「案件」右邊的數字：有新訊息的案件有幾個；沒有是空字串</summary>
    public string LoadUnread() =>
        logic.Unread();

    /// <summary>一個案件的樣品：送來檔案或網址就放上去，回每一個</summary>
    /// <param name="input">哪一張單、樣品的網址</param>
    /// <param name="files">放上來的檔</param>
    /// <param name="actorNo">誰放的：人員的 AD</param>
    /// <param name="design">Design 那一頁的整個網址</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PmLogic.Samples> LoadSample(PmLogic.SampleInput input, IReadOnlyList<IFormFile> files, string actorNo, string design, CancellationToken cancellationToken) =>
        logic.Put(input, await Read(files, cancellationToken), actorNo, design);

    /// <summary>送上來的每一個檔讀成位元組</summary>
    /// <param name="files">送上來的檔</param>
    /// <param name="cancellationToken">請求取消</param>
    public static async Task<List<PmLogic.Upload>> Read(IReadOnlyList<IFormFile> files, CancellationToken cancellationToken)
    {
        var uploads = new List<PmLogic.Upload>();
        foreach (var file in files)
        {
            using var held = new MemoryStream();
            await file.CopyToAsync(held, cancellationToken);
            uploads.Add(new PmLogic.Upload { name = Path.GetFileName(file.FileName), type = string.Concat(file.ContentType), content = held.ToArray() });
        }

        return uploads;
    }

    /// <summary>一個案件的需求聊天框：回問過的每一次</summary>
    /// <param name="input">哪一張單、問的那一句</param>
    /// <param name="actorNo">誰問的：人員的 AD</param>
    public PmLogic.Need LoadNeed(PmLogic.NeedInput input, string actorNo) =>
        logic.Ask(input, actorNo);

    /// <summary>對話裡的一個檔，或一個樣品；沒有是空的</summary>
    /// <param name="id">那個檔的編號</param>
    public PmLogic.Upload? LoadFile(string id) =>
        logic.File(id);
}

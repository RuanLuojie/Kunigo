using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>合約範本：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class ContractService(ContractLogic logic)
{
    /// <summary>可用欄位：Word 檔裡能寫哪些欄位</summary>
    public List<vw_contract> LoadMarks() =>
        logic.OpenMarks();

    /// <summary>範本清單：查詢區條件和排序對得上的那一頁</summary>
    public PageQuery.Found<vw_contract> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>範本紀錄：這一頁的一頁紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(vw_event_log find, int skip, int take) =>
        logic.Log(find, skip, take);

    /// <summary>讀檔：選的檔裡讀到哪些欄位、有沒有寫錯</summary>
    public vw_contract LoadRead(byte[] content) =>
        logic.Read(content);

    /// <summary>儲存：新增一份範本，或改名稱、換檔案</summary>
    public PageData.Answer LoadSaved(IReadOnlyList<vw_contract> rows, string actorNo) =>
        logic.Save(rows, actorNo);

    /// <summary>刪除：刪掉一份範本</summary>
    public PageData.Answer LoadDeleted(long id, string actorNo) =>
        logic.Delete(id, actorNo);

    /// <summary>復原刪除：收回剛才的刪除</summary>
    public PageData.Answer LoadRestored(long id) =>
        logic.Restore(id);

    /// <summary>下載範本：放上去的那個 Word 檔</summary>
    public vw_contract? LoadFile(long id) =>
        logic.File(id);
}

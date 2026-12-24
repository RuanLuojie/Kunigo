using System.Linq.Expressions;
using System.Text.Json;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>合約範本：管理員放公司自己的合約，客戶送出申請後系統照它產生合約</summary>
public class ContractLogic(ContractStore store, ChangeStore changes)
{
    /// <summary>紀錄頁代號：合約範本的紀錄在異動紀錄裡歸在哪一頁</summary>
    private const string PageKey = "contract";

    /// <summary>畫面用到的欄：合約範本一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_contract, vw_contract>> Shown = row => new vw_contract
    {
        id = row.id,
        name = row.name,
        file_id = row.file_id,
        file_name = row.file_name,
        asks_text = row.asks_text,
        whole_text = row.whole_text,
        each_text = row.each_text,
        created_text = row.created_text,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 合約範本

    /// <summary>可用欄位：讓放範本的人看到 Word 檔裡能寫哪些欄位</summary>
    public List<vw_contract> OpenMarks() =>
        store.QueryContractItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_contract.type), value = "field" }], take = 1000 }, row => new vw_contract { name = row.name, kind = row.kind }).rows;

    /// <summary>範本清單：照查詢區的條件、表頭的排序看一頁範本，新建立的在上面</summary>
    public PageQuery.Found<vw_contract> List(PageData.Find find) =>
        store.QueryContractItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_contract.type), value = "template" }), Shown);

    /// <summary>範本紀錄：看誰在什麼時候放了、改了、刪了哪一份範本，新的在上面</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>讀檔：選了檔案還沒儲存時，先看讀到哪些欄位、有沒有寫錯</summary>
    public vw_contract Read(byte[] content) =>
        store.QuerySorted(ContractPaper.Read(content) is { } fields ? JsonSerializer.Serialize(fields) : null);

    /// <summary>儲存：新增一份範本，或改名稱、換檔案；檔裡有寫錯的欄位就不存並說原因</summary>
    public PageData.Answer Save(IReadOnlyList<vw_contract> sent, string actorNo)
    {
        var rows = sent.Select(row =>
        {
            var held = store.QueryContractItem("template", row.id.GetValueOrDefault());
            var made = PageData.Row<contract>(held?.row_text);
            made.id = row.id.GetValueOrDefault();
            made.type = "template";
            made.name = (row.name ?? held?.name)?.Trim();
            made.actor_no = actorNo;
            made.Inverseparent = row.file_name == null ? [] : [new contract { type = "file", name = row.file_name, content = row.content, fields = ContractPaper.Read(row.content ?? []) is { } fields ? JsonSerializer.Serialize(fields) : null, actor_no = actorNo }];

            return made;
        }).ToList();
        store.InsertContractList(rows);

        return PageData.Answer.Success(rows.Count > 1 ? $"已修改 {rows.Count} 筆" : "已儲存 " + rows[0].name, rows[0].id.ToString(), rows[0].name);
    }

    /// <summary>刪除：之後開報價單選不到這一份，10 秒內可以復原</summary>
    public PageData.Answer Delete(long id, string actorNo)
    {
        store.InsertContractList([new contract { type = "remove", parent_id = id, actor_no = actorNo }]);
        var name = store.QueryContractItem("removed", id)!.name;

        return PageData.Answer.Success("已刪除 " + name, id.ToString(), name);
    }

    /// <summary>復原刪除：收回剛才的刪除</summary>
    public PageData.Answer Restore(long id)
    {
        store.DeleteContractList([(store.QueryContractItem("removed", id)?.removed_id).GetValueOrDefault()]);
        var name = store.QueryContractItem("template", id)!.name;

        return PageData.Answer.Success("已復原 " + name, id.ToString(), name);
    }

    /// <summary>下載範本：拿到放上去的那個 Word 檔</summary>
    public vw_contract? File(long id) =>
        store.QueryContractItem("file", id);

    #endregion
}

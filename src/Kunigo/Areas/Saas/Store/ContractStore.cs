using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Kunigo;

namespace Kunigo.Areas.Saas.Store;

/// <summary>合約的資料存取：讓合約範本、案件、客戶看報價單的那一頁讀 vw_contract，寫 contract</summary>
public class ContractStore(KunigoDbContext service)
{
    #region 專用查詢方法

    /// <summary>單一列：拿到某一種列裡的一列，含檔案內容</summary>
    public vw_contract? QueryContractItem(string type, long id) =>
        service.vw_contracts.FirstOrDefault(row => row.type == type && row.id == id);

    /// <summary>列表：照條件、排序拿一頁，只拿要用的欄</summary>
    public PageQuery.Found<vw_contract> QueryContractItems(PageQuery.Search search, Expression<Func<vw_contract, vw_contract>> shape) =>
        PageQuery.Find(service.vw_contracts, search, shape);

    /// <summary>分出欄位：檔裡讀到的欄位分成系統帶的、每一項的、客戶填的，和不能放上去的原因</summary>
    public vw_contract QuerySorted(string? fields) =>
        service.vw_contracts.FromSql($"SELECT c.* FROM contract.sort_fields({fields}::jsonb) AS f CROSS JOIN LATERAL jsonb_populate_record(NULL::contract.vw_contract, to_jsonb(f) - 'asks') AS c").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫入合約範本：新增、修改範本，放上檔案，記下刪除</summary>
    public void InsertContractList(IReadOnlyList<contract> rows)
    {
        service.contracts.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>刪除合約範本的列：拿掉復原掉的那一列</summary>
    public void DeleteContractList(IReadOnlyList<long> ids)
    {
        ids.ToList().ForEach(id => service.Entry(new contract { id = id }).State = EntityState.Deleted);
        service.SaveChanges();
    }

    #endregion
}

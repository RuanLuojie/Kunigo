using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Kunigo;

namespace Kunigo.Areas.Saas.Store;

/// <summary>案件的資料存取：讓客戶、案件兩頁讀 vw_pm，寫 customer、request、pm</summary>
public class PmStore(KunigoDbContext service)
{
    #region 專用查詢方法

    /// <summary>單一列：讓客戶、案件拿到某一種列裡的一列，含原值和檔案內容；樣品確認的多帶代號，只拿得到那個代號看得到的</summary>
    public vw_pm? QueryPmItem(string type, string id, string? key = null) =>
        service.vw_pms.FirstOrDefault(row => row.type == type && row.id == id && (key == null || row.key == key));

    /// <summary>列表：讓客戶、案件照條件、排序拿一頁，只拿要用的欄</summary>
    public PageQuery.Found<vw_pm> QueryPmItems(PageQuery.Search search, Expression<Func<vw_pm, vw_pm>> shape) =>
        PageQuery.Find(service.vw_pms, search, shape);

    /// <summary>客戶的來源：讓客戶頁列出每一種，照加進來的順序，只拿名稱</summary>
    public List<vw_customer> QueryCustomerSources() =>
        [.. service.vw_customers.Where(row => row.type == "source").OrderBy(row => row.id).Select(row => new vw_customer { name = row.name })];

    /// <summary>需求查詢：讓 PM 知道這份需求現在能不能問，問了一句話時找出相關的那幾行</summary>
    public vw_pm QueryNeed(long plan, string said, string? vector, string model) =>
        service.vw_pms.FromSql($"SELECT n.* FROM jsonb_populate_record(NULL::pm.vw_pm, pm.need_find({plan}, {said}, {vector}, {model})) AS n").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫入客戶：新增、修改客戶</summary>
    public void InsertCustomerList(IReadOnlyList<customer> rows)
    {
        service.customers.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>寫入案件：新增、修改洽詢單</summary>
    public void InsertRequestList(IReadOnlyList<request> rows)
    {
        service.requests.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>寫入案件紀錄：記下給樣品、報價、對話這類每一個動作</summary>
    public void InsertPmList(IReadOnlyList<pm> rows)
    {
        service.pms.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>刪除案件紀錄：拿掉復原掉的那一列</summary>
    public void DeletePmList(IReadOnlyList<long> ids)
    {
        ids.ToList().ForEach(id => service.Entry(new pm { id = id }).State = EntityState.Deleted);
        service.SaveChanges();
    }

    #endregion
}

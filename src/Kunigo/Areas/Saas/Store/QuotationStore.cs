using Microsoft.EntityFrameworkCore;
using Models.Kunigo;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Store;

/// <summary>報價的資料存取：讓案件、客戶看報價單的那一頁讀 vw_quotation，寫 quotation</summary>
public class QuotationStore(KunigoDbContext service)
{
    #region 專用查詢方法

    /// <summary>單一列：拿到一張報價單</summary>
    public vw_quotation? QueryQuotationItem(long id) =>
        service.vw_quotations.FirstOrDefault(row => row.type == "sheet" && row.id == id);

    /// <summary>報價單填錯的地方：一個錯一筆，寫出哪一格、要填什麼</summary>
    public List<PageData.Fault> QuerySheetFaults(string items, DateOnly? validUntil, long? templateId) =>
        [.. service.Database.SqlQuery<PageData.Fault>($"SELECT field, message FROM quotation.sheet_faults({items}::jsonb, {validUntil}::date, {templateId}::bigint)")];

    /// <summary>申請表單沒填好的地方：一個錯一筆，寫出哪一格、要填什麼</summary>
    public List<PageData.Fault> QueryApplyFaults(long? fileId, string answers) =>
        [.. service.Database.SqlQuery<PageData.Fault>($"SELECT field, message FROM quotation.apply_faults({fileId}::bigint, {answers}::jsonb)")];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫入報價：開、改一張報價單，記下給了客戶、客戶送出的申請</summary>
    public void InsertQuotationList(IReadOnlyList<quotation> rows)
    {
        service.quotations.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>刪除報價：拿掉還沒給客戶的那一張</summary>
    public void DeleteQuotationList(IReadOnlyList<long> ids)
    {
        ids.ToList().ForEach(id => service.Entry(new quotation { id = id }).State = EntityState.Deleted);
        service.SaveChanges();
    }

    #endregion
}

using Microsoft.EntityFrameworkCore;
using Models.Service;

namespace Kunigo.Areas.Saas.Store;

/// <summary>PM 的頁（客戶、案件）唯一碰資料庫的型別：讀 service 庫的 vw_pm，寫 customer、request、pm</summary>
/// <remarks>客戶是 customer 的列、案件是 request 的列；刪掉客戶、放上來的樣品、給樣品、給報價、跟開發的對話、需求、誰看到哪一則，都是 pm 裡的一列。
/// 走到哪一步、開發進度、有沒有需求由 vw_pm 算。看得到哪幾列由資料庫的 Row-Level Security 決定。</remarks>
public class PmStore(ServiceDbContext service)
{
    #region 專用查詢方法

    /// <summary>單一：某一種列裡編號指到的那一列，整列都讀（含原值、檔案的內容）；沒有是空的</summary>
    /// <param name="type">哪一種列（vw_pm 的 type）</param>
    /// <param name="id">那一列的編號</param>
    public vw_pm? QueryPmItem(string type, string id) =>
        service.vw_pms.FirstOrDefault(row => row.type == type && row.id == id);

    /// <summary>列表：vw_pm 裡對得上每一個條件的列，照指定的欄排好，只拿其中一頁；原值、檔案的內容不讀</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁</param>
    public PageQuery.Found<vw_pm> QueryPmItems(PageQuery.Search search) =>
        PageQuery.Find(service.vw_pms, search, row => new vw_pm
        {
            type = row.type,
            id = row.id,
            name = row.name,
            source = row.source,
            want = row.want,
            budget = row.budget,
            contact = row.contact,
            phone = row.phone,
            email = row.email,
            platform_no = row.platform_no,
            note = row.note,
            kind = row.kind,
            open = row.open,
            cases_text = row.cases_text,
            found_text = row.found_text,
            party_id = row.party_id,
            removed_id = row.removed_id,
            undo = row.undo,
            no = row.no,
            customer = row.customer,
            customer_id = row.customer_id,
            subject = row.subject,
            stage = row.stage,
            stage_text = row.stage_text,
            progress_text = row.progress_text,
            plan = row.plan,
            plan_id = row.plan_id,
            last_text = row.last_text,
            sample_text = row.sample_text,
            quote_text = row.quote_text,
            quote_no = row.quote_no,
            apply_text = row.apply_text,
            contract_text = row.contract_text,
            dev_name = row.dev_name,
            talk_text = row.talk_text,
            pm_no = row.pm_no,
            case_id = row.case_id,
            parent_id = row.parent_id,
            who = row.who,
            letter = row.letter,
            at_text = row.at_text,
            body = row.body,
            dev = row.dev,
            fresh = row.fresh,
            size = row.size,
            content_type = row.content_type,
            files = row.files,
            found = row.found,
            found_say = row.found_say,
            vector = row.vector,
            vector_model = row.vector_model,
            version = row.version,
            given = row.given,
            links = row.links,
            pictures = row.pictures,
            look_text = row.look_text,
            agree_text = row.agree_text,
            actor_no = row.actor_no,
            created_at = row.created_at,
        });

    /// <summary>需求查詢：pm.need_find 從一份需求裡找出和問的那一句相關的那幾行，也回整理好幾行</summary>
    /// <param name="plan">那一份需求（vw_pm 的 plan_id）</param>
    /// <param name="said">問的那一句；空的只算整理好幾行</param>
    /// <param name="vector">問的那一句的向量寫成文字；沒問是空的</param>
    /// <param name="model">站台現在的向量模型</param>
    public string FindNeed(long plan, string said, string? vector, string model) =>
        service.Database.SqlQuery<string>($"SELECT pm.need_find({plan}, {said}, {vector}, {model})::text AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>customer 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列；新的聯絡人掛在新的客戶上時，客戶那一列放在它的 parent</param>
    public void InsertCustomerList(IReadOnlyList<customer> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = service.customers.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            service.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            service.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        service.customers.AddRange(rows.Where(row => row.id == 0));

        service.SaveChanges();
    }

    /// <summary>request 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）；單號和起始狀態由資料庫接</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertRequestList(IReadOnlyList<request> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = service.requests.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            service.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            service.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        service.requests.AddRange(rows.Where(row => row.id == 0));

        service.SaveChanges();
    }

    /// <summary>pm 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertPmList(IReadOnlyList<pm> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = service.pms.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            service.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            service.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        service.pms.AddRange(rows.Where(row => row.id == 0));

        service.SaveChanges();
    }

    /// <summary>pm 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeletePmList(IReadOnlyList<long> ids) =>
        service.pms.Where(row => ids.Contains(row.id)).ExecuteDelete();

    #endregion
}

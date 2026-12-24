using System.Globalization;
using System.Linq.Expressions;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Models.Kunigo;
using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Vector;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>案件：PM 跟客戶確認樣品、報價，跟開發來回，看出每個案件走到哪一步</summary>
public class PmLogic(PmStore store, DesignStore designs, QuotationStore quotations, ContractStore contracts, ChangeStore changes, VectorEncoder encoder)
{
    /// <summary>紀錄頁代號：案件的紀錄在異動紀錄裡歸在哪一頁</summary>
    private const string PageKey = "pm";

    /// <summary>畫面用到的欄：案件一頁只拿這幾欄出去</summary>
    private static readonly Expression<Func<vw_pm, vw_pm>> Shown = row => new vw_pm
    {
        id = row.id,
        no = row.no,
        customer = row.customer,
        subject = row.subject,
        stage = row.stage,
        stage_text = row.stage_text,
        fresh = row.fresh,
        progress_text = row.progress_text,
        last_text = row.last_text,
        contact = row.contact,
        source = row.source,
        sample_text = row.sample_text,
        look_text = row.look_text,
        agree_text = row.agree_text,
        quote_text = row.quote_text,
        apply_text = row.apply_text,
        contract_text = row.contract_text,
        dev_name = row.dev_name,
        talk_text = row.talk_text,
        acts = row.acts,
        plan = row.plan,
        changed_by = row.changed_by,
        changed_text = row.changed_text,
    };

    #region 案件

    /// <summary>案件清單：讓 PM 照查詢區的條件、表頭的排序看一頁案件，最近有動靜的在上面</summary>
    public PageQuery.Found<vw_pm> List(PageData.Find find) =>
        store.QueryPmItems(PageData.Search(find, Shown, new PageQuery.Term { field = nameof(vw_pm.type), value = "case" }), Shown);

    /// <summary>案件的階段：查詢區的下拉選單要列的每一個，照先後</summary>
    public List<vw_pm> Stages() =>
        store.QueryPmItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = "stage" }], take = 1000 }, row => new vw_pm { stage = row.stage, stage_text = row.stage_text }).rows;

    /// <summary>案件紀錄：讓 PM 看誰在什麼時候對案件做了什麼</summary>
    public PageQuery.Found<vw_event_log> Log(vw_event_log find, int skip, int take) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, find, skip, take));

    /// <summary>一個案件：面板裡對話、樣品、需求、報價那幾塊看它現在怎樣；沒有這個案件是空的</summary>
    public vw_pm? OpenCase(int id) =>
        store.QueryPmItem("case", id.ToString());

    /// <summary>給客戶樣品：PM 讓客戶能用網址看樣品好了的那一版</summary>
    public PageData.Answer Give(int id, string actorNo)
    {
        store.InsertPmList([new pm { type = "sample", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"第 {row.version} 版可以看了，把網址傳給 {row.contact}", row.id, row.subject);
    }

    /// <summary>客戶已確認：客戶在電話、LINE 說可以了，PM 替他記下確認了給的那一版</summary>
    public PageData.Answer Agree(int id, string actorNo)
    {
        designs.InsertDesignList([new design { type = "agree", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"已記下 {row.contact} 確認了第 {row.version} 版", row.id, row.subject);
    }

    /// <summary>報價已給：PM 讓客戶在案件的網址上看得到還沒給的那一張報價單</summary>
    public PageData.Answer Quote(int id, string actorNo)
    {
        quotations.InsertQuotationList([new quotation { type = "give", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"已記下報價給了 {row.customer}，編號 {row.quote_no}", row.id, row.subject);
    }

    /// <summary>追進度：PM 在跟開發的對話裡問訂單做到哪裡</summary>
    public PageData.Answer Chase(int id, string actorNo)
    {
        store.InsertPmList([new pm { type = "chase", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"已在開發對話裡追 {row.no} 的進度", row.id, row.subject);
    }

    /// <summary>退回上一階段：PM 把走錯一步的案件退回前一步，已取消的回到取消前</summary>
    public PageData.Answer Back(int id, string actorNo)
    {
        store.InsertPmList([new pm { type = "back", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"{row.no} 退回「{row.stage_text}」", row.id, row.subject);
    }

    /// <summary>取消案件：PM 停掉這張單</summary>
    public PageData.Answer Cancel(int id, string actorNo)
    {
        store.InsertPmList([new pm { type = "cancel", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"已取消 {row.no}", row.id, row.subject);
    }

    /// <summary>復原：PM 收回剛剛的退回、取消</summary>
    public PageData.Answer Restore(int id)
    {
        store.DeletePmList([(store.QueryPmItem("case", id.ToString())?.removed_id).GetValueOrDefault()]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success($"已復原 {row.no}，現在是「{row.stage_text}」", row.id, row.subject);
    }

    /// <summary>停用客戶的網址：PM 讓客戶的樣品網址打不開</summary>
    public PageData.Answer Stop(int id, string actorNo)
    {
        designs.InsertDesignList([new design { type = "stop", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success("已停用網址", row.id, row.subject);
    }

    /// <summary>重新產生客戶的網址：PM 換一個新網址給客戶，舊的打不開</summary>
    public PageData.Answer Renew(int id, string actorNo)
    {
        designs.InsertDesignList([new design { type = "link", request_id = id, actor_no = actorNo }]);
        var row = store.QueryPmItem("case", id.ToString())!;

        return PageData.Answer.Success("已產生新的網址", row.id, row.subject);
    }

    #endregion

    #region 跟開發的對話

    /// <summary>跟開發的對話：PM、開發看一個案件來回說的每一則，看過的不再算未讀</summary>
    public List<vw_pm> OpenChat(int id, string actorNo, int accountId)
    {
        var turns = store.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = "chat" }, new PageQuery.Term { field = nameof(vw_pm.case_id), value = id.ToString() }],
            take = 1000,
        }, row => new vw_pm
        {
            letter = row.letter,
            who = row.who,
            at_text = row.at_text,
            body = row.body,
            picture_ids = row.picture_ids,
            picture_names = row.picture_names,
            file_ids = row.file_ids,
            file_names = row.file_names,
            file_sizes = row.file_sizes,
        }).rows;

        if (store.QueryPmItem("case", id.ToString())?.fresh > 0)
        {
            store.InsertPmList([new pm { type = "seen", request_id = id, actor_no = actorNo, account_id = accountId }]);
        }

        return turns;
    }

    /// <summary>在對話說一句：PM、開發在案件的對話接一則，可以附檔；放的 PLAN.md 成為這個案件的需求</summary>
    public PageData.Answer Talk(int id, pm row, string actorNo)
    {
        row.Inverseparent.Append(row).ToList().ForEach(one =>
        {
            one.type = one == row ? "chat" : "file";
            one.request_id = id;
            one.actor_no = actorNo;
        });
        store.InsertPmList([row]);

        return PageData.Answer.Success("已送出", id.ToString());
    }

    /// <summary>案件的未讀數：功能選單「案件」右邊的數字，讓人知道有幾個案件的對話還沒看</summary>
    public string Unread() =>
        store.QueryPmItem("fresh", "0")!.fresh.GetValueOrDefault().ToString("#");

    /// <summary>下載檔案：PM、開發拿到對話裡的檔、一版樣品，或客戶在樣品附的檔</summary>
    public vw_pm? File(string id) =>
        store.QueryPmItem("file", id);

    #endregion

    #region 樣品

    /// <summary>樣品：PM、開發看一個案件的每一版樣品</summary>
    public List<vw_pm> OpenSamples(int id) =>
        store.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = "version" }, new PageQuery.Term { field = nameof(vw_pm.case_id), value = id.ToString() }],
            take = 1000,
        }, row => new vw_pm
        {
            version = row.version,
            name = row.name,
            who = row.who,
            at_text = row.at_text,
            file_ids = row.file_ids,
            file_names = row.file_names,
            file_sizes = row.file_sizes,
        }).rows;

    /// <summary>客戶的網址：PM 給客戶的那個網址裡的代號；停用了、還沒給過是空的</summary>
    public string? OpenKey(int id) =>
        designs.QueryDesignItem("book", id.ToString())?.key;

    /// <summary>放上樣品：開發放上一版樣品（檔案或網址），對話裡也看得到放了什麼</summary>
    public PageData.Answer Put(int id, pm row, string actorNo)
    {
        var url = string.IsNullOrWhiteSpace(row.body) ? Array.Empty<pm>() : [new pm { name = row.body, body = row.body }];
        var chat = new pm { type = "chat", request_id = id, actor_no = actorNo, Inverseparent = [.. row.Inverseparent, .. url] };
        chat.Inverseparent.ToList().ForEach(one =>
        {
            one.type = "sample_put";
            one.request_id = id;
            one.actor_no = actorNo;
        });
        store.InsertPmList([chat]);

        return PageData.Answer.Success("已放上樣品", id.ToString());
    }

    #endregion

    #region 需求

    /// <summary>需求問答：PM 看一個案件問過的每一次需求，舊的在前</summary>
    public List<vw_pm> OpenAsks(int id) =>
        store.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = "ask" }, new PageQuery.Term { field = nameof(vw_pm.case_id), value = id.ToString() }],
            take = 1000,
        }, row => new vw_pm
        {
            letter = row.letter,
            who = row.who,
            at_text = row.at_text,
            body = row.body,
            found_say = row.found_say,
            found_names = row.found_names,
            found_purposes = row.found_purposes,
            found_lines = row.found_lines,
        }).rows;

    /// <summary>能不能問：PM 知道這個案件的需求現在能不能問，不能的寫出還差什麼</summary>
    public vw_pm OpenNeed(int id) =>
        store.QueryNeed((store.QueryPmItem("case", id.ToString())?.plan_id).GetValueOrDefault(), "", null, encoder.Model);

    /// <summary>問需求：PM 拿客戶問的一句話，從需求裡找出相關的原文</summary>
    public PageData.Answer Ask(int id, pm row, string actorNo)
    {
        row.type = "ask";
        row.request_id = id;
        row.actor_no = actorNo;
        row.body = string.Concat(row.body).Trim();
        var vector = "[" + string.Join(",", encoder.Encode("query", row.body).Select(number => number.ToString("R", CultureInfo.InvariantCulture))) + "]";
        row.found = store.QueryNeed((store.QueryPmItem("case", id.ToString())?.plan_id).GetValueOrDefault(), row.body, vector, encoder.Model).found;
        store.InsertPmList([row]);

        return PageData.Answer.Success("已記下", id.ToString());
    }

    #endregion

    #region 報價

    /// <summary>報價：PM 看一個案件的每一張報價單，新的在前</summary>
    public List<vw_pm> OpenQuotes(int id) =>
        store.QueryPmItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_pm.type), value = "quote" }, new PageQuery.Term { field = nameof(vw_pm.case_id), value = id.ToString() }],
            take = 1000,
        }, row => new vw_pm
        {
            id = row.id,
            quote_no = row.quote_no,
            state_text = row.state_text,
            valid_text = row.valid_text,
            given_text = row.given_text,
            template_name = row.template_name,
            items = row.items,
            total_text = row.total_text,
            applied_text = row.applied_text,
            answers = row.answers,
            contract_id = row.contract_id,
            can_edit = row.can_edit,
            can_drop = row.can_drop,
        }).rows;

    /// <summary>合約範本：開報價單時能選的每一份</summary>
    public List<vw_contract> OpenTemplates() =>
        contracts.QueryContractItems(new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_contract.type), value = "template" }], take = 1000 }, row => new vw_contract { id = row.id, name = row.name }).rows;

    /// <summary>範本的問題：一份範本都沒有、或要選一份時寫的那一行</summary>
    public string OpenTemplateFault() =>
        string.Concat(quotations.QuerySheetFaults("[]", null, null).Where(one => one.field == nameof(quotation.template_id)).Select(one => one.message));

    /// <summary>儲存報價單：PM 開一張新的，或改還沒給客戶的那一張；填錯的寫出是哪一格；was 是打開時看到的每一項，只動改過的</summary>
    public PageData.Answer SaveQuote(int id, long sheet, quotation sent, IReadOnlyList<Item> items, IReadOnlyList<Item> was, string actorNo)
    {
        sent.items = JsonSerializer.Serialize(items);
        var faults = quotations.QuerySheetFaults(sent.items, sent.valid_until, sent.template_id);

        if (faults.Count > 0)
        {
            return new PageData.Answer { kind = "error", message = string.Join("；", faults.Select(one => one.message)), faults = faults };
        }

        var made = PageData.Row<quotation>(quotations.QueryQuotationItem(sheet)?.row_text);
        made.id = sheet;
        made.type = "sheet";
        made.request_id = id;
        made.items = sent.items;
        made.seen = sheet == 0 || was.Count == 0 ? null : JsonSerializer.Serialize(was);
        made.valid_until = sent.valid_until;
        made.template_id = sent.template_id;
        made.actor_no = actorNo;
        quotations.InsertQuotationList([made]);
        var row = quotations.QueryQuotationItem(made.id)!;

        return PageData.Answer.Success($"已儲存 {row.quote_no}", id.ToString(), row.quote_no);
    }

    /// <summary>刪除報價單：PM 拿掉還沒給客戶的那一張</summary>
    public PageData.Answer DropQuote(int id, long sheet)
    {
        var row = quotations.QueryQuotationItem(sheet);
        quotations.DeleteQuotationList([sheet]);

        return PageData.Answer.Success($"已刪除 {row?.quote_no}", id.ToString(), row?.quote_no);
    }

    /// <summary>下載合約：PM 拿到客戶送出申請後產生的 Word 檔</summary>
    public vw_contract? Contract(long sheet)
    {
        var row = contracts.QueryContractItem("contract", sheet);
        row?.content = ContractPaper.Fill(row.content!, JsonSerializer.Deserialize<ContractPaper.Filled>(row.filled!)!);

        return row;
    }

    #endregion

    #region 模型

    /// <summary>報價單的一項：整張報價單的項目存在一欄裡（quotation 的 items），資料庫沒有一項的型別</summary>
    public class Item
    {
        /// <summary>代號：資料庫發給這一項的；新加的是空的</summary>
        public string? id { get; set; }

        /// <summary>名稱：這一項是什麼</summary>
        public string? name { get; set; }

        /// <summary>數量：幾個</summary>
        public string? quantity { get; set; }

        /// <summary>單價：一個多少錢，新台幣元</summary>
        public string? price { get; set; }

        /// <summary>數量的字：三位一個逗號</summary>
        [BindNever]
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public string? quantity_text { get; set; }

        /// <summary>單價的字：三位一個逗號</summary>
        [BindNever]
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public string? price_text { get; set; }

        /// <summary>小計的字：數量乘單價，三位一個逗號</summary>
        [BindNever]
        [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
        public string? amount_text { get; set; }
    }

    /// <summary>客戶填的一格：申請表單填的每一格存在一欄裡（quotation 的 answers），資料庫沒有一格的型別</summary>
    public class Told
    {
        /// <summary>名稱：那一格叫什麼</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>內容：客戶填的字</summary>
        public string? value { get; set; }
    }

    #endregion
}

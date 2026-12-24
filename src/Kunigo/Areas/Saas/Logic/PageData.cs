using System.ComponentModel.DataAnnotations;
using System.Linq.Expressions;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Transactions;
using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>公版的頁共用的形狀：畫面送來的查詢、動作，回給畫面的寫入的結果；和一頁資料、一頁紀錄怎麼查</summary>
public static class PageData
{
    #region 機械動作

    /// <summary>查詢條件：查詢區填的格子變成查詢的條件，空的不算</summary>
    public static IEnumerable<PageQuery.Term> Terms(Find find) =>
        find.has.Where(one => one.Value.Trim() != "").Select(one => new PageQuery.Term { field = one.Key, how = "has", value = one.Value.Trim() })
            .Concat(find.@is.Where(one => one.Value != "").Select(one => new PageQuery.Term { field = one.Key, how = "is", value = one.Value }))
            .Concat(find.least.Select(one => new PageQuery.Term { field = one.Key, how = "least", value = one.Value }))
            .Concat(find.most.Select(one => new PageQuery.Term { field = one.Key, how = "most", value = one.Value }));

    /// <summary>一頁的查法：這一頁固定的條件加上畫面送來的條件和排序；只能照這一頁拿出去的欄查、排，其他的欄名當成不認得</summary>
    public static PageQuery.Search Search<TRow>(Find find, Expression<Func<TRow, TRow>> shape, params PageQuery.Term[] only)
    {
        var shown = ((MemberInitExpression)shape.Body).Bindings.Select(one => one.Member.Name).ToHashSet();

        return new PageQuery.Search
        {
            terms = [.. only, .. Terms(find).Select(one => shown.Contains(one.field) ? one : new PageQuery.Term())],
            sort = shown.Contains(string.Concat(find.sort)) ? find.sort : null,
            desc = find.desc,
            skip = find.start,
            take = Math.Clamp(find.length, 1, 500),
            seek = find.seek,
        };
    }

    /// <summary>紀錄條件：這一頁的紀錄，可以只看某一筆、照操作人員或名稱查</summary>
    public static PageQuery.Search LogSearch(string page, vw_event_log find, int skip, int take) => new()
    {
        terms =
        [
            new PageQuery.Term { field = nameof(vw_event_log.page), value = page },
            .. new[] { (field: nameof(vw_event_log.target_no), how: "is", value: find.target_no), (field: nameof(vw_event_log.actor_text), how: "has", value: find.actor_text), (field: nameof(vw_event_log.target_name), how: "has", value: find.target_name) }
                .Where(one => !string.IsNullOrWhiteSpace(one.value))
                .Select(one => new PageQuery.Term { field = one.field, how = one.how, value = one.value!.Trim() }),
        ],
        skip = Math.Max(skip, 0),
        take = Math.Clamp(take, 1, 100),
    };

    /// <summary>整列：vw_ 帶著的那一列原值變成要寫回去的一列；還沒有的是空的一列</summary>
    public static TRow Row<TRow>(string? text) => JsonSerializer.Deserialize<TRow>(text ?? "{}", Rows)!;

    /// <summary>改過的一列：現在的樣子，換上表單送來的那幾欄；沒送的維持原值</summary>
    public static TRow Row<TRow>(string? text, object sent)
    {
        var row = Row<TRow>(text);
        sent.GetType().GetProperties()
            .Select(one => (value: one.GetValue(sent), column: typeof(TRow).GetProperty(one.Name)))
            .Where(one => one.value != null && one.column != null).ToList()
            .ForEach(one => one.column!.SetValue(row, one.value));

        return row;
    }

    /// <summary>整列的讀法：時刻讀成世界標準時間，寫回資料庫是同一個時刻</summary>
    private static readonly JsonSerializerOptions Rows = new() { Converters = { new UtcTime() } };

    /// <summary>時刻的讀法：帶時區的時刻換成世界標準時間</summary>
    private sealed class UtcTime : JsonConverter<DateTime>
    {
        /// <summary>讀：帶時區的字變成時刻</summary>
        public override DateTime Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) => reader.GetDateTimeOffset().UtcDateTime;

        /// <summary>寫：時刻變成帶時區的字</summary>
        public override void Write(Utf8JsonWriter writer, DateTime value, JsonSerializerOptions options) => writer.WriteStringValue(new DateTimeOffset(value));
    }

    /// <summary>一起做完：裡面的每一次寫入都做成了才算，有一次不行就全部不寫</summary>
    public static TransactionScope Whole() => new(TransactionScopeOption.Required, new TransactionOptions { IsolationLevel = IsolationLevel.ReadCommitted });

    /// <summary>編號：畫面送來的編號換成數字；不是數字的當成沒有這一筆</summary>
    public static int Number(string? id) => int.TryParse(id, out var number) ? number : 0;

    #endregion

    #region 模型

    /// <summary>查詢內容：公版的頁查一頁資料送來的</summary>
    public class Find
    {
        /// <summary>頁代號：哪一頁送來的</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>從第幾筆：這一頁從第幾筆開始（第一筆是 0）</summary>
        public int start { get; set; }

        /// <summary>拿幾筆：這一頁拿幾筆</summary>
        public int length { get; set; } = 10;

        /// <summary>排序欄：照哪一欄排（那一頁讀的 vw_ 的欄名）；空的照這一頁原本的順序</summary>
        [StringLength(40)]
        public string? sort { get; set; }

        /// <summary>由大到小：是不是倒過來排</summary>
        public bool desc { get; set; }

        /// <summary>輸入框的條件：欄名和打的字（包含）</summary>
        public Dictionary<string, string> has { get; set; } = [];

        /// <summary>下拉選單的條件：欄名和選的值（一樣）</summary>
        public Dictionary<string, string> @is { get; set; } = [];

        /// <summary>滑桿的條件：欄名和最少要多少</summary>
        public Dictionary<string, string> least { get; set; } = [];

        /// <summary>滑桿的條件：欄名和最多是多少</summary>
        public Dictionary<string, string> most { get; set; } = [];

        /// <summary>剛存好的那一筆的編號：有值時回它所在的那一頁</summary>
        [StringLength(64)]
        public string? seek { get; set; }
    }

    /// <summary>寫入的動作回給畫面的：kind 是 success、error、warning、info，message 是要顯示的字</summary>
    public class Answer
    {
        /// <summary>種類：success、error、warning、info</summary>
        public string kind { get; set; } = "info";

        /// <summary>訊息：畫面要顯示的字</summary>
        public string message { get; set; } = string.Empty;

        /// <summary>寫好的那一筆的編號：資料表換到它所在的那一頁</summary>
        public string? id { get; set; }

        /// <summary>開出來的那一筆的編號：這個動作在別頁開了一筆（例：替客戶開的案件），畫面放一個連結過去；沒開的是空的</summary>
        public string? made { get; set; }

        /// <summary>名稱：寫好的那一筆的名稱</summary>
        public string? name { get; set; }

        /// <summary>設定連結：剛發的設定連結；沒發的是空的</summary>
        public string? link { get; set; }

        /// <summary>設定連結那一列的標題：「王小明 的設定連結」</summary>
        public string? label { get; set; }

        /// <summary>到期時間：設定連結的到期時間，台北時間，2026-12-14 14:30 的格式</summary>
        public string? until { get; set; }

        /// <summary>要去的網址：做成之後瀏覽器要開的那一頁（例：外部服務的授權頁）；不用去別頁是空的</summary>
        public string? url { get; set; }

        /// <summary>沒做時每一個欄位的錯：哪一格、寫什麼；不是欄位的錯是零筆</summary>
        public List<Fault> faults { get; set; } = [];

        /// <summary>做成了：成功的結果和要顯示的字</summary>
        public static Answer Success(string message, string? id = null, string? name = null) => new() { kind = "success", message = message, id = id, name = name };

        /// <summary>沒做：失敗的結果和原因</summary>
        public static Answer Error(string message) => new() { kind = "error", message = message };

        /// <summary>找不到：要改的那一筆已經被別人刪掉</summary>
        public static Answer Gone() => Error("這一筆已經不存在，重新整理後再看");
    }

    /// <summary>一個欄位的錯：寫入的動作回給畫面，畫在那一格下面</summary>
    public class Fault
    {
        /// <summary>欄位：哪一格（表單的欄位名稱）</summary>
        public string field { get; set; } = string.Empty;

        /// <summary>錯誤：那一格下面要寫的錯</summary>
        public string message { get; set; } = string.Empty;
    }

    #endregion
}

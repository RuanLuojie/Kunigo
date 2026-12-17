using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using Models.Event;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Grant;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>公版的頁共用的形狀：畫面送來的查詢、動作，回給畫面的一頁資料、一頁紀錄、寫入的結果；和紀錄怎麼查、怎麼寫成一列</summary>
/// <remarks>紀錄存在 event 庫 event_log 的 change 列：誰（employee_no）、哪一筆的名稱（target）、哪一頁、哪一筆、做了什麼、改了哪些欄位（message 的 JSON）。</remarks>
public static class PageData
{
    #region 機械動作

    /// <summary>查詢區填的條件接成查詢的條件：輸入框是包含打的字，下拉選單是一樣；空的不算</summary>
    /// <param name="find">畫面送來的查詢</param>
    public static IEnumerable<PageQuery.Term> Terms(Find find) =>
        find.has.Where(one => one.Value.Trim() != "").Select(one => new PageQuery.Term { field = one.Key, how = "has", value = one.Value.Trim() })
            .Concat(find.@is.Where(one => one.Value != "").Select(one => new PageQuery.Term { field = one.Key, how = "is", value = one.Value }));

    /// <summary>查紀錄的條件：這一頁的紀錄，新的在上面；可以只看某一筆的、照操作的人、照哪一筆查</summary>
    /// <param name="page">哪一頁的紀錄（vw_change 的 page）</param>
    /// <param name="find">畫面送來的：哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public static PageQuery.Search LogSearch(string page, LogFind find) => new()
    {
        terms =
        [
            new PageQuery.Term { field = nameof(vw_change.page), value = page },
            .. new[] { (field: nameof(vw_change.target_no), how: "is", value: find.no), (field: nameof(vw_change.actor_name), how: "has", value: find.who), (field: nameof(vw_change.target_name), how: "has", value: find.name) }
                .Where(one => !string.IsNullOrWhiteSpace(one.value))
                .Select(one => new PageQuery.Term { field = one.field, how = one.how, value = one.value!.Trim() }),
        ],
        sort = nameof(vw_change.id),
        desc = true,
        skip = Math.Max(find.skip, 0),
        take = Math.Clamp(find.take, 1, 100),
    };

    /// <summary>查到的紀錄攤成一行一行：時間、誰、做了什麼、哪一筆、改了哪些欄位</summary>
    /// <param name="found">查到的那一頁紀錄</param>
    public static LogSheet LogLines(PageQuery.Found<vw_change> found) => new()
    {
        total = found.total,
        rows = [.. found.rows.Select(one => new LogLine
        {
            at = one.created_text ?? "",
            who = one.actor_name ?? one.actor_no ?? "—",
            act = one.action_name ?? "",
            name = one.target_name ?? "",
            notes = [.. JsonSerializer.Deserialize<List<Change>>(one.changes ?? "[]")!.Select(change => $"{change.name}：{Shown(change.from)} → {Shown(change.to)}")],
        })],
    };

    /// <summary>一件事寫成 event_log 的一列 change</summary>
    /// <param name="page">哪一頁（vw_change 的 page）</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="no">哪一筆：那一筆在那一頁的編號</param>
    /// <param name="name">那一筆現在的名稱</param>
    /// <param name="action">create、update、delete、restore</param>
    /// <param name="changes">改了的每一個欄位；值一樣的不記</param>
    public static event_log ChangeRow(string page, string actorNo, string no, string name, string action, IEnumerable<Change> changes) => new()
    {
        type = "change",
        employee_no = actorNo,
        target = name,
        message = JsonSerializer.Serialize(new { page, no, action, changes = changes.Where(one => one.from != one.to).ToList() }),
    };

    /// <summary>紀錄裡的一個值：空的寫「—」</summary>
    /// <param name="value">值</param>
    private static string Shown(string value) =>
        new[] { value }.Where(one => one != "").DefaultIfEmpty("—").First();

    #endregion

    #region 模型

    /// <summary>查一頁資料要的</summary>
    public class Find
    {
        /// <summary>哪一頁的代號</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>從第幾筆開始（第一筆是 0）</summary>
        public int start { get; set; }

        /// <summary>拿幾筆</summary>
        public int length { get; set; } = 10;

        /// <summary>照哪一欄排（那一頁讀的 vw_ 的欄名）；空的照這一頁原本的順序</summary>
        [StringLength(40)]
        public string? sort { get; set; }

        /// <summary>是不是由大到小</summary>
        public bool desc { get; set; }

        /// <summary>輸入框的條件：欄名和打的字（包含）</summary>
        public Dictionary<string, string> has { get; set; } = [];

        /// <summary>下拉選單的條件：欄名和選的值（一樣）</summary>
        public Dictionary<string, string> @is { get; set; } = [];

        /// <summary>剛存好的那一筆的編號：有值時回它所在的那一頁</summary>
        [StringLength(64)]
        public string? seek { get; set; }
    }

    /// <summary>一頁資料</summary>
    /// <typeparam name="TRow">一筆的形狀</typeparam>
    public class Sheet<TRow>
    {
        /// <summary>這一頁的每一筆</summary>
        public List<TRow> rows { get; set; } = [];

        /// <summary>對得上條件的一共幾筆</summary>
        public int total { get; set; }

        /// <summary>這一頁從第幾筆開始</summary>
        public int start { get; set; }

        /// <summary>要找的那一筆對不對得上現在的條件</summary>
        public bool seen { get; set; } = true;
    }

    /// <summary>查紀錄要的</summary>
    public class LogFind
    {
        /// <summary>哪一頁的代號</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>只看這一筆的紀錄：那一筆的編號；空的是這一頁全部的紀錄</summary>
        [StringLength(64)]
        public string? no { get; set; }

        /// <summary>操作的人的姓名（包含）</summary>
        [StringLength(100)]
        public string? who { get; set; }

        /// <summary>哪一筆的名稱（包含）</summary>
        [StringLength(255)]
        public string? name { get; set; }

        /// <summary>從第幾筆開始</summary>
        public int skip { get; set; }

        /// <summary>拿幾筆</summary>
        public int take { get; set; } = 20;
    }

    /// <summary>一頁紀錄</summary>
    public class LogSheet
    {
        /// <summary>這一頁的每一行，新的在上面</summary>
        public List<LogLine> rows { get; set; } = [];

        /// <summary>對得上條件的一共幾筆</summary>
        public int total { get; set; }
    }

    /// <summary>紀錄的一行</summary>
    public class LogLine
    {
        /// <summary>時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>誰做的</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>做了什麼</summary>
        public string act { get; set; } = string.Empty;

        /// <summary>哪一筆</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>改了哪些欄位：「名稱：舊值 → 新值」</summary>
        public List<string> notes { get; set; } = [];
    }

    /// <summary>紀錄裡改的一個欄位</summary>
    public class Change
    {
        /// <summary>欄位的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>舊值</summary>
        public string from { get; set; } = string.Empty;

        /// <summary>新值</summary>
        public string to { get; set; } = string.Empty;
    }

    /// <summary>對一筆做一件事要的</summary>
    public class ActInput : IPressed
    {
        /// <summary>哪一頁的代號</summary>
        [StringLength(20)]
        public string kind { get; set; } = string.Empty;

        /// <summary>哪一筆的編號</summary>
        [StringLength(64)]
        public string id { get; set; } = string.Empty;

        /// <summary>做什麼：那一頁自己定（例：delete、restore）</summary>
        [StringLength(20)]
        public string action { get; set; } = string.Empty;

        string IPressed.Page => "Index";

        IEnumerable<string> IPressed.Keys => [action];
    }

    /// <summary>寫入的動作回給畫面的：kind 是 success、error、warning、info，message 是要顯示的字</summary>
    public class Answer
    {
        /// <summary>success、error、warning、info</summary>
        public string kind { get; set; } = "info";

        /// <summary>要顯示的字</summary>
        public string message { get; set; } = string.Empty;

        /// <summary>寫好的那一筆的編號：資料表換到它所在的那一頁</summary>
        public string? id { get; set; }

        /// <summary>寫好的那一筆的名稱</summary>
        public string? name { get; set; }

        /// <summary>做成了</summary>
        /// <param name="message">要顯示的字</param>
        /// <param name="id">寫好的那一筆的編號</param>
        /// <param name="name">寫好的那一筆的名稱</param>
        public static Answer Success(string message, string? id = null, string? name = null) => new() { kind = "success", message = message, id = id, name = name };

        /// <summary>沒做，說原因</summary>
        /// <param name="message">要顯示的字</param>
        public static Answer Error(string message) => new() { kind = "error", message = message };
    }

    #endregion
}

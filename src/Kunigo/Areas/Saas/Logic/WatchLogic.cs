using System.Globalization;
using System.Text.Json;
using Models.Event;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>監控台的現況：現在怎樣、哪裡要注意</summary>
/// <remarks>數字、比較、要注意的原因、長條圖都由 vw_watch 算好，這裡只照 type 拿要的那幾種，攤成畫面要的形狀。</remarks>
public class WatchLogic(WatchStore store)
{
    /// <summary>沒說看多久時看這一段</summary>
    private const string DefaultRange = "24h";

    /// <summary>要注意的一頁幾筆</summary>
    private const int PageSize = 5;

    /// <summary>每一種功能在設定裡的代號</summary>
    private static readonly Dictionary<string, string> Sets = new() { ["mail"] = "mail", ["security"] = "cf" };

    /// <summary>監控台的「設定」那顆按鈕在目錄上的代碼</summary>
    private const string SettingsCode = "manage-watch.settings";

    /// <summary>畫面上的時間用台北時間</summary>
    private static readonly TimeZoneInfo Taipei = TimeZoneInfo.FindSystemTimeZoneById("Asia/Taipei");

    #region 監控台

    /// <summary>監控台的內容：看一種功能的每一件事，或一筆要注意的</summary>
    /// <param name="accountId">登入的帳號編號</param>
    /// <param name="range">看多久；沒有這一種就看近 24 小時</param>
    /// <param name="part">看哪一種功能；沒有這一種就看第一種</param>
    /// <param name="item">看哪一筆要注意的；不在這一段時間裡就看這一種功能的全部</param>
    /// <param name="page">要注意的第幾頁</param>
    public Board Open(int accountId, string? range, string? part, string? item, int page)
    {
        // 看多久、看哪一種功能：送來的對不到就用一開始的那一個
        var ranges = store.QueryWatchItems("range");
        var at = ranges.Where(row => row.range == range).Concat(ranges.Where(row => row.range == DefaultRange)).First();
        var parts = store.QueryWatchItems("part", at.range).Select(row => new Part
        {
            part = string.Concat(row.part),
            set = Sets[row.part!],
            range = string.Concat(row.range),
            name = string.Concat(row.name),
            total = row.total.GetValueOrDefault(),
            level = string.Concat(row.level),
            state_text = string.Concat(row.state_text),
        }).ToList();
        var own = parts.Where(row => row.part == part).Concat(parts).First();

        // 工作區：那一筆找得到就看那一筆，不然看這一種功能的每一件事
        var details = new[] { item }.OfType<string>().Select(one => store.QueryWatchItem(at.range!, one)).OfType<vw_watch>().Where(row => row.part == own.part).ToList();
        var tiles = details.Count > 0 ? [] : store.QueryWatchItems("tile", at.range, own.part);

        // 要注意的：這一頁的那幾筆；頁數超過就停在最後一頁
        var pages = Math.Max(1, (own.total + PageSize - 1) / PageSize);
        var seen = Math.Clamp(page, 1, pages);
        var events = store.QueryWatchItems("event", at.range, own.part, (seen - 1) * PageSize, PageSize);

        // 處理的地方：只列他進得去的；在這一頁的設定處理的，換到設定那一邊的這一種
        var codes = store.QueryWatchItems("place", part: own.part).Select(row => row.go_code).OfType<string>().ToList();
        var places = store.QueryGrantItems(accountId, [.. codes, .. details.Select(row => row.go_code).OfType<string>()]).Select(row => new Place
        {
            code = string.Concat(row.code),
            mark = row.code == SettingsCode ? "set" : "page",
            set = own.set,
            title = row.code == SettingsCode ? own.name + "的設定" : string.Concat(row.title),
            action = row.code == SettingsCode ? "Index" : string.Concat(row.action),
            controller = string.Concat(row.controller),
        }).ToList();

        return new Board
        {
            ranges = ranges,
            range = at,
            parts = parts,
            part = own,
            item = details.Select(row => row.id).FirstOrDefault(),
            tiles = [.. tiles.Select(row => new Tile { row = row, chart = Read<Chart>(row.chart) })],
            details = [.. details.Select(row => new Detail
            {
                row = row,
                chart = Read<Chart>(row.chart),
                facts = Read<List<string[]>>(row.facts),
                recent = Read<List<string[]>>(row.recent),
                places = [.. places.Where(one => one.code == row.go_code)],
            })],
            events = events,
            page = seen,
            pages = [.. Enumerable.Range(1, pages)],
            places = [.. places.Where(one => codes.Contains(one.code))],
            clock = TimeZoneInfo.ConvertTime(DateTimeOffset.UtcNow, Taipei).ToString("HH:mm:ss", CultureInfo.InvariantCulture),
        };
    }

    /// <summary>vw_watch 用 JSON 帶的那幾欄讀成畫面要的形狀；空的是一份空的</summary>
    /// <param name="text">那一欄的值</param>
    private static T Read<T>(string? text) where T : new() =>
        string.IsNullOrEmpty(text) ? new T() : JsonSerializer.Deserialize<T>(text) ?? new T();

    #endregion

    #region 模型

    /// <summary>監控台的內容</summary>
    public class Board
    {
        /// <summary>看多久能選的每一種</summary>
        public List<vw_watch> ranges { get; set; } = [];

        /// <summary>現在看多久</summary>
        public vw_watch range { get; set; } = new();

        /// <summary>每一種功能，和它現在有幾件要注意的</summary>
        public List<Part> parts { get; set; } = [];

        /// <summary>現在看的那一種功能</summary>
        public Part part { get; set; } = new();

        /// <summary>正在看的那一筆要注意的的編號；看這一種功能的全部時是空的</summary>
        public string? item { get; set; }

        /// <summary>這一種功能的每一件事；正在看一筆要注意的時是空的</summary>
        public List<Tile> tiles { get; set; } = [];

        /// <summary>正在看的那一筆要注意的，零或一筆</summary>
        public List<Detail> details { get; set; } = [];

        /// <summary>要注意的，現在這一頁的那幾筆</summary>
        public List<vw_watch> events { get; set; } = [];

        /// <summary>要注意的現在第幾頁</summary>
        public int page { get; set; }

        /// <summary>要注意的每一頁的頁碼</summary>
        public List<int> pages { get; set; } = [];

        /// <summary>能處理這一種功能、他也進得去的每一頁</summary>
        public List<Place> places { get; set; } = [];

        /// <summary>什麼時候更新的，時:分:秒</summary>
        public string clock { get; set; } = string.Empty;
    }

    /// <summary>一種功能現在怎樣</summary>
    public class Part
    {
        /// <summary>代號：mail、security、line、nas</summary>
        public string part { get; set; } = string.Empty;

        /// <summary>在設定裡的代號：mail、cf、line、nas</summary>
        public string set { get; set; } = string.Empty;

        /// <summary>看多久</summary>
        public string range { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>要注意的共幾筆</summary>
        public int total { get; set; }

        /// <summary>serious、notice、fine</summary>
        public string level { get; set; } = string.Empty;

        /// <summary>幾件嚴重、幾件注意</summary>
        public string state_text { get; set; } = string.Empty;
    }

    /// <summary>處理的地方：一頁，或這一頁的設定</summary>
    public class Place
    {
        /// <summary>在目錄上的代碼</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>page 是另一頁；set 是這一頁的設定那一邊</summary>
        public string mark { get; set; } = string.Empty;

        /// <summary>在設定裡的代號</summary>
        public string set { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string title { get; set; } = string.Empty;

        /// <summary>網址的動作</summary>
        public string action { get; set; } = string.Empty;

        /// <summary>網址的控制器</summary>
        public string controller { get; set; } = string.Empty;
    }

    /// <summary>一件事</summary>
    public class Tile
    {
        /// <summary>名稱、現在多少、跟前一段比、要注意的原因</summary>
        public vw_watch row { get; set; } = new();

        /// <summary>這一段時間的長條圖</summary>
        public Chart chart { get; set; } = new();
    }

    /// <summary>一筆要注意的</summary>
    public class Detail
    {
        /// <summary>程度、發生什麼事、處理結果、時間</summary>
        public vw_watch row { get; set; } = new();

        /// <summary>它的走勢</summary>
        public Chart chart { get; set; } = new();

        /// <summary>現況，一項一組：名稱、值</summary>
        public List<string[]> facts { get; set; } = [];

        /// <summary>最近的事件，一件一組：時間、做了什麼</summary>
        public List<string[]> recent { get; set; } = [];

        /// <summary>處理它的那一頁，零或一頁</summary>
        public List<Place> places { get; set; } = [];
    }

    /// <summary>長條圖</summary>
    public class Chart
    {
        /// <summary>三條橫線左邊的字，由上往下</summary>
        public List<string> lines { get; set; } = [];

        /// <summary>每一根長條，舊的在前</summary>
        public List<Bar> bars { get; set; } = [];

        /// <summary>橫軸最左、中間、最右的時間</summary>
        public List<string> axis { get; set; } = [];
    }

    /// <summary>一根長條</summary>
    public class Bar
    {
        /// <summary>多少</summary>
        public string text { get; set; } = string.Empty;

        /// <summary>高度，佔整張圖高的百分比</summary>
        public decimal height { get; set; }

        /// <summary>從什麼時候到什麼時候</summary>
        public string when { get; set; } = string.Empty;
    }

    #endregion
}

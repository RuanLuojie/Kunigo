using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>一版樣品裡的檔：ZIP 拆開、其他的照原樣；找出有哪幾頁、叫什麼、照什麼順序排</summary>
/// <remarks>一頁是一個 HTML 檔；一個 HTML 都沒有時，一張圖片是一頁。</remarks>
public static partial class DesignBundle
{
    /// <summary>副檔名對到的內容種類；沒列到的是下載用的種類</summary>
    private static readonly Dictionary<string, string> Types = new()
    {
        [".png"] = "image/png", [".jpg"] = "image/jpeg", [".jpeg"] = "image/jpeg", [".gif"] = "image/gif", [".webp"] = "image/webp",
        [".html"] = "text/html; charset=utf-8", [".htm"] = "text/html; charset=utf-8", [".css"] = "text/css; charset=utf-8",
        [".js"] = "text/javascript; charset=utf-8", [".mjs"] = "text/javascript; charset=utf-8", [".json"] = "application/json; charset=utf-8",
        [".svg"] = "image/svg+xml", [".ico"] = "image/x-icon", [".woff2"] = "font/woff2", [".woff"] = "font/woff", [".ttf"] = "font/ttf", [".mp4"] = "video/mp4",
    };

    /// <summary>拆開一版樣品：每一個檔、每一頁</summary>
    /// <param name="uploads">放上來的每一個檔</param>
    public static Book Open(IEnumerable<PmLogic.Upload> uploads)
    {
        // ZIP 拆開，全部都在同一個資料夾裡時拿掉那一層
        var files = Bare([.. uploads.SelectMany(one => Extension(one.name) == ".zip" ? Unzip(one.content) : [new Piece { path = one.name, body = one.content }])]);
        var pages = Pages(files);

        // 只有一頁的都叫 index.html：每一版的檔名不一樣，還是同一頁；path 是它真的檔
        pages.Where(one => pages.Count == 1 && !one.file.Contains('/')).ToList().ForEach(one => one.file = "index.html");

        return new Book { files = files, pages = pages };
    }

    /// <summary>網址對到哪一個檔：照寫的、少寫 .html 的、資料夾的首頁；沒有是空的</summary>
    /// <param name="files">每一個檔</param>
    /// <param name="name">網址裡的路徑</param>
    public static Piece? Find(IReadOnlyList<Piece> files, string name)
    {
        var want = name.TrimEnd('/');

        return new[] { want, want + ".html", (want + "/index.html").TrimStart('/') }
            .Select(one => files.FirstOrDefault(file => file.path.Equals(one, StringComparison.OrdinalIgnoreCase)))
            .FirstOrDefault(one => one != null);
    }

    /// <summary>一個檔的內容種類</summary>
    /// <param name="name">檔名</param>
    public static string TypeOf(string name) =>
        Types.GetValueOrDefault(Extension(name), "application/octet-stream");

    /// <summary>是不是網頁</summary>
    /// <param name="name">檔名</param>
    public static bool IsHtml(string name) =>
        Extension(name) is ".html" or ".htm";

    /// <summary>小寫的副檔名，含點</summary>
    /// <param name="name">檔名</param>
    public static string Extension(string name) =>
        Path.GetExtension(name).ToLowerInvariant();

    #region 機械動作

    /// <summary>拆開 ZIP；讀不懂的是零個檔</summary>
    /// <param name="raw">ZIP 的內容</param>
    private static List<Piece> Unzip(byte[] raw)
    {
        try
        {
            using var zip = new ZipArchive(new MemoryStream(raw), ZipArchiveMode.Read);

            return [.. zip.Entries.Where(one => !one.FullName.EndsWith('/') && !one.FullName.EndsWith('\\') && !one.FullName.StartsWith("__MACOSX/", StringComparison.Ordinal)).Select(one =>
            {
                using var held = new MemoryStream();
                using var body = one.Open();
                body.CopyTo(held);
                return new Piece { path = one.FullName.Replace('\\', '/'), body = held.ToArray() };
            })];
        }
        catch (InvalidDataException)
        {
            return [];
        }
    }

    /// <summary>全部都在同一個資料夾裡時，拿掉那一層；還有共同的一層就再拿</summary>
    /// <param name="files">每一個檔</param>
    private static List<Piece> Bare(List<Piece> files)
    {
        var top = files.Select(one => one.path.Split('/')[0] + "/").FirstOrDefault("/");

        return files.Count > 0 && files.All(one => one.path.StartsWith(top, StringComparison.Ordinal))
            ? Bare([.. files.Select(one => new Piece { path = one.path[top.Length..], body = one.body })])
            : files;
    }

    /// <summary>有哪幾頁：首頁在最前面，其他照首頁裡連結的順序，首頁沒有連到的照檔名</summary>
    /// <param name="files">每一個檔</param>
    private static List<Page> Pages(List<Piece> files)
    {
        var sheets = files.Where(one => IsHtml(one.path)).OrderBy(one => one.path, StringComparer.OrdinalIgnoreCase).ToList();

        // 沒有網頁：一張圖片一頁
        if (sheets.Count == 0)
        {
            return [.. files.Where(one => TypeOf(one.path).StartsWith("image/", StringComparison.Ordinal) && Extension(one.path) is not (".svg" or ".ico"))
                .Select(one => new Page { file = one.path, path = one.path, name = Path.GetFileNameWithoutExtension(one.path), sign = Convert.ToHexStringLower(MD5.HashData(one.body)) })];
        }

        var home = sheets.FirstOrDefault(one => one.path.Equals("index.html", StringComparison.OrdinalIgnoreCase)) ?? sheets[0];
        var links = Links().Matches(Text(home)).Select(one => Find(sheets, Aim(home.path, one.Groups[1].Value))).OfType<Piece>();
        var order = new[] { home }.Concat(links).Concat(sheets).Distinct().ToList();
        var titles = order.Select(one => WebUtility.HtmlDecode(Tags().Replace(Title().Match(Text(one)).Groups[1].Value, "")).Trim()).ToList();

        // 每一頁的標題後面都接著同一個系統的名稱（例：「客戶 - Kunigo」）：拿掉
        var tail = order.Count > 1 ? Tail().Match(titles[0]).Value : "";
        var cut = tail != "" && titles.All(one => one.EndsWith(tail, StringComparison.Ordinal)) ? tail.Length : 0;
        var names = order.Select((one, at) => new[] { titles[at][..^cut], one.path }.First(name => name != "")).ToList();

        return [.. order.Select((one, at) =>
        {
            // 這一頁跟它用到的樣式、程式、圖，有一個不一樣就是改過
            var uses = Uses().Matches(Text(one)).Select(two => Aim(one.path, two.Groups[1].Value)).Select(path => files.FirstOrDefault(file => file.path == path)).OfType<Piece>().Where(file => !IsHtml(file.path)).Distinct();
            using var sum = IncrementalHash.CreateHash(HashAlgorithmName.MD5);
            new[] { one }.Concat(uses).ToList().ForEach(file => sum.AppendData(file.body));

            // 好幾頁同一個標題：後面加檔名才分得出來
            return new Page
            {
                file = one.path,
                path = one.path,
                name = names.Count(name => name == names[at]) > 1 ? $"{names[at]}（{one.path}）" : names[at],
                sign = Convert.ToHexStringLower(sum.GetHashAndReset()),
            };
        })];
    }

    /// <summary>一個網頁的字</summary>
    /// <param name="file">那個檔</param>
    private static string Text(Piece file) =>
        Encoding.UTF8.GetString(file.body);

    /// <summary>一個連結指到哪一個檔；指到外面的是空字串</summary>
    /// <param name="from">連結寫在哪一個檔</param>
    /// <param name="href">連結寫的</param>
    private static string Aim(string from, string href)
    {
        if (Outside().IsMatch(href))
        {
            return "";
        }

        // 從那個檔的資料夾往下走；「..」退一層
        var way = new List<string>(href.StartsWith('/') ? [] : from.Split('/')[..^1]);
        foreach (var step in Uri.UnescapeDataString(WebUtility.HtmlDecode(href).Split('?', '#')[0]).Split('/').Where(one => one is not ("" or ".")))
        {
            if (step != "..")
            {
                way.Add(step);
            }
            else if (way.Count > 0)
            {
                way.RemoveAt(way.Count - 1);
            }
        }

        return string.Join('/', way);
    }

    [GeneratedRegex("<a\\b[^>]*\\bhref=\"([^\"]*)\"", RegexOptions.IgnoreCase)]
    private static partial Regex Links();

    [GeneratedRegex("\\b(?:src|href)=\"([^\"]*)\"", RegexOptions.IgnoreCase)]
    private static partial Regex Uses();

    [GeneratedRegex("<title[^>]*>([\\s\\S]*?)</title>", RegexOptions.IgnoreCase)]
    private static partial Regex Title();

    [GeneratedRegex("<[^>]*>")]
    private static partial Regex Tags();

    [GeneratedRegex("\\s[-|–]\\s[^-|–]+$")]
    private static partial Regex Tail();

    [GeneratedRegex("^([a-z]+:|//|#)", RegexOptions.IgnoreCase)]
    private static partial Regex Outside();

    #endregion

    #region 模型

    /// <summary>一版樣品拆開後的樣子</summary>
    public class Book
    {
        /// <summary>每一個檔</summary>
        public List<Piece> files { get; set; } = [];

        /// <summary>每一頁，照左邊清單的順序</summary>
        public List<Page> pages { get; set; } = [];
    }

    /// <summary>樣品裡的一個檔</summary>
    public class Piece
    {
        /// <summary>在樣品裡的路徑</summary>
        public string path { get; set; } = string.Empty;

        /// <summary>內容</summary>
        public byte[] body { get; set; } = [];
    }

    /// <summary>一頁</summary>
    public class Page
    {
        /// <summary>這一頁的代號：它的檔；只有一頁的是 index.html</summary>
        public string file { get; set; } = string.Empty;

        /// <summary>它真的檔</summary>
        public string path { get; set; } = string.Empty;

        /// <summary>名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>內容的指紋：它和它用到的檔有一個改了就不一樣</summary>
        public string sign { get; set; } = string.Empty;
    }

    #endregion
}

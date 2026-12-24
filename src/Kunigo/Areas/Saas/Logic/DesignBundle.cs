using System.IO.Compression;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;
using Microsoft.Extensions.Caching.Memory;
using Models.Kunigo;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>樣品拆解：把一版樣品的檔（ZIP 拆開）整理成每一個檔和每一頁，讓樣品確認照順序列出頁面</summary>
public static partial class DesignBundle
{
    /// <summary>內容種類對照：讓樣品的檔用正確的種類送給瀏覽器</summary>
    private static readonly Dictionary<string, string> Types = new()
    {
        [".png"] = "image/png", [".jpg"] = "image/jpeg", [".jpeg"] = "image/jpeg", [".gif"] = "image/gif", [".webp"] = "image/webp",
        [".html"] = "text/html; charset=utf-8", [".htm"] = "text/html; charset=utf-8", [".css"] = "text/css; charset=utf-8",
        [".js"] = "text/javascript; charset=utf-8", [".mjs"] = "text/javascript; charset=utf-8", [".json"] = "application/json; charset=utf-8",
        [".svg"] = "image/svg+xml", [".ico"] = "image/x-icon", [".woff2"] = "font/woff2", [".woff"] = "font/woff", [".ttf"] = "font/ttf", [".mp4"] = "video/mp4",
    };

    /// <summary>打開一版樣品：讓樣品確認拿到每一個檔和每一頁，10 分鐘內再看同一版不用重拆；左邊清單先照首頁的連結順序列網頁，再列自己放上來的其他檔（網頁用到的不列），最後是網址；同名的檔後面那一個加上 (2)</summary>
    public static Book Open(IMemoryCache cache, vw_pm version, Func<string, vw_pm?> find) =>
        cache.GetOrCreate("design-" + version.id, entry =>
        {
            entry.SlidingExpiration = TimeSpan.FromMinutes(10);

            var sent = new List<Piece>();
            foreach (var one in (version.file_ids ?? []).Select(id => new { id, row = find(id) }).Where(one => one.row != null))
            {
                var whole = new Piece { id = one.id, path = string.Concat(one.row!.name), body = one.row.content ?? [] };
                var inside = new List<Piece>();

                try
                {
                    using var zip = Extension(whole.path) == ".zip" ? new ZipArchive(new MemoryStream(whole.body), ZipArchiveMode.Read) : null;
                    foreach (var part in (zip?.Entries ?? Enumerable.Empty<ZipArchiveEntry>()).Where(part => !part.FullName.EndsWith('/') && !part.FullName.EndsWith('\\') && !part.FullName.StartsWith("__MACOSX/", StringComparison.Ordinal)))
                    {
                        using var held = new MemoryStream();
                        using var body = part.Open();
                        body.CopyTo(held);
                        inside.Add(new Piece { path = part.FullName.Replace('\\', '/'), body = held.ToArray() });
                    }
                }
                catch (InvalidDataException)
                {
                    inside.Clear();
                }

                sent.AddRange(inside.Any(part => IsHtml(part.path) || IsPicture(part.path)) ? inside : [whole]);
            }

            var files = Bare(sent);
            var used = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var one in files)
            {
                var name = one.path;
                for (var at = 2; !used.Add(one.path); at++)
                {
                    one.path = $"{name[..^Path.GetExtension(name).Length]} ({at}){Path.GetExtension(name)}";
                }
            }

            var pages = new List<Page>();
            var sheets = files.Where(one => IsHtml(one.path)).OrderBy(one => one.path, StringComparer.OrdinalIgnoreCase).ToList();
            if (sheets.Count == 0)
            {
                pages.AddRange(files.Where(one => IsPicture(one.path))
                    .Select(one => new Page { file = one.path, path = one.path, name = Path.GetFileNameWithoutExtension(one.path), sign = Convert.ToHexStringLower(MD5.HashData(one.body)) }));
            }
            else
            {
                var home = sheets.FirstOrDefault(one => one.path.Equals("index.html", StringComparison.OrdinalIgnoreCase)) ?? sheets[0];
                var links = Links().Matches(Text(home)).Select(one => Find(sheets, Aim(home.path, one.Groups[1].Value))).OfType<Piece>();
                var order = new[] { home }.Concat(links).Concat(sheets).Distinct().ToList();
                var titles = order.Select(one => WebUtility.HtmlDecode(Tags().Replace(Title().Match(Text(one)).Groups[1].Value, "")).Trim()).ToList();

                var tail = order.Count > 1 ? Tail().Match(titles[0]).Value : "";
                var cut = tail != "" && titles.All(one => one.EndsWith(tail, StringComparison.Ordinal)) ? tail.Length : 0;
                var names = order.Select((one, at) => new[] { titles[at][..^cut], one.path }.First(name => name != "")).ToList();

                pages.AddRange(order.Select((one, at) =>
                {
                    var uses = Uses().Matches(Text(one)).Select(two => Aim(one.path, two.Groups[1].Value)).Select(path => files.FirstOrDefault(file => file.path == path)).OfType<Piece>().Where(file => !IsHtml(file.path)).Distinct();
                    using var sum = IncrementalHash.CreateHash(HashAlgorithmName.MD5);
                    new[] { one }.Concat(uses).ToList().ForEach(file => sum.AppendData(file.body));

                    return new Page
                    {
                        file = one.path,
                        path = one.path,
                        name = names.Count(name => name == names[at]) > 1 ? $"{names[at]}（{one.path}）" : names[at],
                        sign = Convert.ToHexStringLower(sum.GetHashAndReset()),
                    };
                }));
            }

            var web = sheets.Count > 0;
            var texts = files.Where(one => IsHtml(one.path) || Extension(one.path) is ".css" or ".js" or ".mjs").Select(Text).ToList();
            pages.AddRange(files.Where(one => one.id != null && !IsHtml(one.path) && (web || !IsPicture(one.path)))
                .Where(one => !web || (Extension(one.path) is not (".css" or ".js" or ".mjs" or ".json" or ".map" or ".ico" or ".woff" or ".woff2" or ".ttf" or ".otf")
                    && !texts.Any(text => text.Contains(one.path, StringComparison.Ordinal) || text.Contains(Uri.EscapeDataString(one.path), StringComparison.Ordinal))))
                .OrderBy(one => IsPicture(one.path) ? 0 : 1)
                .Select(one => new Page { file = one.path, path = one.path, name = one.path, kind = IsPicture(one.path) ? "page" : "file", href = one.id!, sign = Convert.ToHexStringLower(MD5.HashData(one.body)) }));
            pages.AddRange((version.links ?? []).Distinct().Select(one => new { link = one, sign = Convert.ToHexStringLower(MD5.HashData(Encoding.UTF8.GetBytes(one))) })
                .Select(one => new Page { file = "link-" + one.sign, name = one.link, kind = "link", href = one.link, sign = one.sign }));

            pages.Where(one => pages.Count == 1 && !one.file.Contains('/')).ToList().ForEach(one => one.file = "index.html");

            return new Book { files = files, pages = pages };
        })!;

    /// <summary>網址對檔：讓樣品裡的連結、網址找到它指的那一個檔</summary>
    public static Piece? Find(IReadOnlyList<Piece> files, string name)
    {
        var want = name.TrimEnd('/');

        return new[] { want, want + ".html", (want + "/index.html").TrimStart('/') }
            .Select(one => files.FirstOrDefault(file => file.path.Equals(one, StringComparison.OrdinalIgnoreCase)))
            .FirstOrDefault(one => one != null);
    }

    /// <summary>內容種類：讓一個檔用正確的種類送給瀏覽器</summary>
    public static string TypeOf(string name) =>
        Types.GetValueOrDefault(Extension(name), "application/octet-stream");

    /// <summary>是不是網頁：分出要當一頁看的檔</summary>
    public static bool IsHtml(string name) =>
        Extension(name) is ".html" or ".htm";

    /// <summary>是不是圖片：分出沒有網頁時可以當一頁看的檔</summary>
    public static bool IsPicture(string name) =>
        TypeOf(name).StartsWith("image/", StringComparison.Ordinal) && Extension(name) != ".ico";

    /// <summary>副檔名：分辨檔的種類用的小寫副檔名</summary>
    public static string Extension(string name) =>
        Path.GetExtension(name).ToLowerInvariant();

    #region 機械動作

    /// <summary>拿掉外層資料夾：讓樣品的路徑從網站的根開始，不帶壓縮時多包的那一層</summary>
    private static List<Piece> Bare(List<Piece> files)
    {
        var top = files.Select(one => one.path.Split('/')[0] + "/").FirstOrDefault("/");

        return files.Count > 0 && files.All(one => one.path.StartsWith(top, StringComparison.Ordinal))
            ? Bare([.. files.Select(one => new Piece { path = one.path[top.Length..], body = one.body })])
            : files;
    }

    /// <summary>網頁的字：讀樣品網頁的內容來找連結和標題</summary>
    private static string Text(Piece file) =>
        Encoding.UTF8.GetString(file.body);

    /// <summary>連結的目標：算出網頁裡一個連結指到樣品裡的哪一個檔</summary>
    private static string Aim(string from, string href)
    {
        if (Outside().IsMatch(href))
        {
            return "";
        }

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

    /// <summary>超連結：找出網頁裡每一個連結的 href，排頁面的順序用</summary>
    [GeneratedRegex("<a\\b[^>]*\\bhref=\"([^\"]*)\"", RegexOptions.IgnoreCase)]
    private static partial Regex Links();

    /// <summary>用到的檔：找出網頁的 src、href，算頁面的內容指紋用</summary>
    [GeneratedRegex("\\b(?:src|href)=\"([^\"]*)\"", RegexOptions.IgnoreCase)]
    private static partial Regex Uses();

    /// <summary>頁面標題：找出網頁的 title，當這一頁的名稱</summary>
    [GeneratedRegex("<title[^>]*>([\\s\\S]*?)</title>", RegexOptions.IgnoreCase)]
    private static partial Regex Title();

    /// <summary>標籤：拿掉標題裡夾的 HTML 標籤</summary>
    [GeneratedRegex("<[^>]*>")]
    private static partial Regex Tags();

    /// <summary>標題共同的結尾：找出「 - 網站名稱」這類每一頁都有的結尾，名稱裡拿掉</summary>
    [GeneratedRegex("\\s[-|–]\\s[^-|–]+$")]
    private static partial Regex Tail();

    /// <summary>外部連結：分出指到樣品外面的網址、錨點</summary>
    [GeneratedRegex("^([a-z]+:|//|#)", RegexOptions.IgnoreCase)]
    private static partial Regex Outside();

    #endregion

    #region 模型：從樣品的檔拆出來的，資料庫裡沒有這幾種列

    /// <summary>拆開的樣品：一版樣品的每一個檔和每一頁</summary>
    public class Book
    {
        /// <summary>每一個檔：樣品裡的全部檔</summary>
        public List<Piece> files { get; set; } = [];

        /// <summary>每一頁：照左邊清單順序的頁面</summary>
        public List<Page> pages { get; set; } = [];
    }

    /// <summary>樣品的檔：樣品裡的一個檔</summary>
    public class Piece
    {
        /// <summary>檔案編號：自己放上來的檔才有，壓縮檔裡的是空的</summary>
        public string? id { get; set; }

        /// <summary>路徑：這個檔在樣品裡的位置</summary>
        public string path { get; set; } = string.Empty;

        /// <summary>內容：這個檔的位元組</summary>
        public byte[] body { get; set; } = [];
    }

    /// <summary>頁面：左邊清單的一項，樣品裡的一頁、一個檔或一個網址</summary>
    public class Page
    {
        /// <summary>頁面代號：這一頁的檔；只有一頁時是 index.html</summary>
        public string file { get; set; } = string.Empty;

        /// <summary>實際的檔：這一頁真正讀的檔</summary>
        [JsonIgnore]
        public string path { get; set; } = string.Empty;

        /// <summary>名稱：左邊清單上寫的名字</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>怎麼看：page 在中間直接看，file 下載，link 打開網址</summary>
        public string kind { get; set; } = "page";

        /// <summary>去哪裡拿：file 是檔案編號，link 是網址，page 是空的</summary>
        public string href { get; set; } = string.Empty;

        /// <summary>內容指紋：這一頁和它用到的檔有改就不一樣，跟上一版比用</summary>
        [JsonIgnore]
        public string sign { get; set; } = string.Empty;

        /// <summary>跟上一版比：有改、新的；沒變是空的</summary>
        public string mark { get; set; } = string.Empty;
    }

    #endregion
}

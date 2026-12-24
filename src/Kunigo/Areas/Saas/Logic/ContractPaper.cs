using System.IO.Compression;
using System.Text;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;
using System.Xml;
using System.Xml.Linq;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>合約檔：從範本的 Word 檔讀出寫了哪些 {{欄位}}，產生合約時換上內容、字的樣子照範本</summary>
public static partial class ContractPaper
{
    /// <summary>檔案種類：Word 檔送給瀏覽器時的種類</summary>
    public const string Kind = "application/vnd.openxmlformats-officedocument.wordprocessingml.document";

    /// <summary>讀檔上限：拆開之後最多讀多少位元組，超過的當成不是 Word 檔</summary>
    private const int Limit = 64 * 1024 * 1024;

    /// <summary>讀出欄位：讓放範本的人知道檔裡寫了哪些欄位；不是 Word 檔的是空的</summary>
    public static List<Field>? Read(byte[] content) =>
        Unzip(content)?.Where(one => Written().IsMatch(one.path)).OrderBy(one => one.path, StringComparer.Ordinal).SelectMany(one => Lines(Parse(one.body))).SelectMany(line =>
        {
            var in_row = line.Any(one => Row(one) != null);
            var words = string.Concat(line.Select(one => one.Value));
            var good = Marks().Matches(words).Where(one => one.Groups[1].Value.Trim() != "").Select(one => new Field { at = one.Index, name = one.Groups[1].Value.Trim(), in_row = in_row });
            var rest = Marks().Replace(words, one => one.Groups[1].Value.Trim() != "" ? new string(' ', one.Length) : one.Value);
            var bad = Loose().Matches(rest).Select(one => new Field { at = one.Index, name = one.Value.Trim(), in_row = in_row, broken = true });

            return good.Concat(bad).OrderBy(one => one.at);
        }).ToList();

    /// <summary>換上內容：把範本的 {{欄位}} 換成這張訂單的內容，寫了每一項欄位的那一列照項數長出來</summary>
    public static byte[] Fill(byte[] content, Filled filled)
    {
        var names = filled.each.SelectMany(one => one.Keys).ToHashSet();
        var files = Unzip(content)!;

        foreach (var file in files.Where(one => Written().IsMatch(one.path)))
        {
            var sheet = Parse(file.body);
            var lines = Lines(sheet);
            var rows = lines.Where(line => Marks().Matches(string.Concat(line.Select(one => one.Value))).Any(one => names.Contains(one.Groups[1].Value.Trim()))).Select(line => Row(line[0])).OfType<XElement>().Distinct().ToList();

            lines.Where(line => !line[0].Ancestors().Any(rows.Contains)).ToList().ForEach(line => Swap(line, filled.whole));

            foreach (var row in rows)
            {
                row.AddBeforeSelf(filled.each.Select((item, at) =>
                {
                    var copy = new XElement(row);
                    copy.DescendantsAndSelf().Attributes().Where(one => one.Name.LocalName is "paraId" or "textId").Remove();
                    copy.Descendants().Where(one => at > 0 && (one.Name.LocalName is "bookmarkStart" or "bookmarkEnd")).Remove();
                    Lines(copy).ForEach(line => Swap(line, filled.whole.Concat(item).ToDictionary()));

                    return copy;
                }).ToList());
                row.Remove();
            }

            using var held = new MemoryStream();
            using (var writer = XmlWriter.Create(held, new XmlWriterSettings { Encoding = new UTF8Encoding(false), CheckCharacters = false }))
            {
                sheet.Save(writer);
            }

            file.body = held.ToArray();
        }

        using var made = new MemoryStream();
        using (var zip = new ZipArchive(made, ZipArchiveMode.Create, true))
        {
            foreach (var file in files)
            {
                using var body = zip.CreateEntry(file.path).Open();
                body.Write(file.body);
            }
        }

        return made.ToArray();
    }

    #region 機械動作

    /// <summary>拆開 Word 檔：變成一個個檔；不是 Word 檔、太大、裡面的字讀不出來的是空的</summary>
    private static List<Piece>? Unzip(byte[] raw)
    {
        try
        {
            using var zip = new ZipArchive(new MemoryStream(raw), ZipArchiveMode.Read);
            var files = new List<Piece>();
            var left = Limit;

            foreach (var one in zip.Entries.Where(one => !one.FullName.EndsWith('/')))
            {
                using var body = one.Open();
                using var held = new MemoryStream();
                var part = new byte[81920];

                for (var size = body.Read(part); size > 0; size = body.Read(part))
                {
                    left -= size;

                    if (left < 0)
                    {
                        return null;
                    }

                    held.Write(part, 0, size);
                }

                files.Add(new Piece { path = one.FullName.Replace('\\', '/'), body = held.ToArray() });
            }

            files.Where(one => Written().IsMatch(one.path)).ToList().ForEach(one => Parse(one.body));

            return files.Any(one => Body().IsMatch(one.path)) ? files : null;
        }
        catch (Exception error) when (error is InvalidDataException or XmlException or NotSupportedException)
        {
            return null;
        }
    }

    /// <summary>讀一個檔的內容：不讀外部的東西，空白照原樣留著</summary>
    private static XDocument Parse(byte[] body)
    {
        using var reader = XmlReader.Create(new MemoryStream(body), new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null });

        return XDocument.Load(reader, LoadOptions.PreserveWhitespace);
    }

    /// <summary>每一段的字：Word 把一段字拆成好幾截，一段是一串截</summary>
    private static List<List<XElement>> Lines(XContainer sheet) =>
        [.. sheet.Descendants().Where(one => one.Name.LocalName == "t" && Paragraph(one) != null).GroupBy(Paragraph).Select(one => one.ToList())];

    /// <summary>所在的段落：一截字屬於最近的那一段</summary>
    private static XElement? Paragraph(XElement one) =>
        one.Ancestors().FirstOrDefault(up => up.Name.LocalName == "p");

    /// <summary>所在的表格列：一截字在哪一列；沒寫在表格裡的是空的</summary>
    private static XElement? Row(XElement one) =>
        one.Ancestors().FirstOrDefault(up => up.Name.LocalName == "tr");

    /// <summary>換一段的字：內容寫進欄位開頭的那一截，字的樣子就是那一截的樣子</summary>
    private static void Swap(List<XElement> line, IReadOnlyDictionary<string, string> values)
    {
        foreach (var mark in Marks().Matches(string.Concat(line.Select(one => one.Value))).Where(one => values.ContainsKey(one.Groups[1].Value.Trim())).Reverse())
        {
            var said = string.Concat(values[mark.Groups[1].Value.Trim()].Where(XmlConvert.IsXmlChar));
            var start = 0;

            foreach (var one in line)
            {
                var size = one.Value.Length;
                var from = Math.Clamp(mark.Index - start, 0, size);
                var to = Math.Clamp(mark.Index + mark.Length - start, 0, size);

                if (to > from)
                {
                    one.Value = one.Value[..from] + (mark.Index >= start ? said : "") + one.Value[to..];
                    one.SetAttributeValue(XNamespace.Xml + "space", "preserve");
                }

                start += size;
            }
        }
    }

    /// <summary>有字的檔：Word 檔裡放內文、頁首、頁尾、註腳的那幾個</summary>
    [GeneratedRegex("^word/(document|header|footer|footnotes|endnotes)\\d*\\.xml$", RegexOptions.IgnoreCase)]
    private static partial Regex Written();

    /// <summary>內文的檔：有它才是 Word 檔</summary>
    [GeneratedRegex("^word/document\\d*\\.xml$", RegexOptions.IgnoreCase)]
    private static partial Regex Body();

    /// <summary>欄位的寫法：{{名稱}}</summary>
    [GeneratedRegex("\\{\\{([^{}]*)\\}\\}")]
    private static partial Regex Marks();

    /// <summary>沒成對的寫法：落單的 {{ 或 }} 和旁邊的字</summary>
    [GeneratedRegex("\\{\\{[^{}]{0,20}\\}{0,2}|[^{}\\s]{0,20}\\}\\}")]
    private static partial Regex Loose();

    #endregion

    #region 模型

    /// <summary>一個欄位：檔裡寫的一個 {{欄位}}</summary>
    public class Field
    {
        /// <summary>位置：在那一段的第幾個字</summary>
        [JsonIgnore]
        public int at { get; set; }

        /// <summary>名稱：{{ }} 裡的字；沒成對的是那一段原文</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>有沒有寫在表格裡：每一項的欄位要寫在表格裡</summary>
        public bool in_row { get; set; }

        /// <summary>有沒有成對：{{ 或 }} 落單的是 true</summary>
        public bool broken { get; set; }
    }

    /// <summary>要換上去的內容：vw_contract 的 filled</summary>
    public class Filled
    {
        /// <summary>整份合約一個值的：欄位名稱和內容</summary>
        public Dictionary<string, string> whole { get; set; } = [];

        /// <summary>每一項的：報價單的每一項，欄位名稱和內容</summary>
        public List<Dictionary<string, string>> each { get; set; } = [];
    }

    /// <summary>一個檔：Word 檔拆開後的一個檔</summary>
    private sealed class Piece
    {
        /// <summary>路徑：在 Word 檔裡的位置</summary>
        public string path { get; set; } = string.Empty;

        /// <summary>內容：檔的位元組</summary>
        public byte[] body { get; set; } = [];
    }

    #endregion
}

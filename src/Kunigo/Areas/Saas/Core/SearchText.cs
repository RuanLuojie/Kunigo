using System.Text;
using Microsoft.AspNetCore.Html;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace Kunigo.Areas.Saas.Core;

/// <summary>搜尋的字：讓人員在搜到的列上看到打的字在哪裡，全形半形、大小寫當成一樣</summary>
public static class SearchText
{
    /// <summary>比對用的字：把一段字換成資料庫比對時的樣子</summary>
    public static string Fold(string? text) =>
        string.Concat(string.Concat(text).EnumerateRunes().Select(rune => rune.ToString().Normalize(NormalizationForm.FormKC).ToLowerInvariant()));

    /// <summary>每一個字：把搜尋框打的字照空白拆開</summary>
    public static List<string> Words(string? find) =>
        [.. Fold(find).Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)];

    /// <summary>有那個字的一行：名稱裡沒有的字，從說過的話裡找出有它的那一行，太前面的字用「…」帶過</summary>
    public static string Line(string? name, string? said, IReadOnlyList<string> words)
    {
        var ask = words.FirstOrDefault(word => !Fold(name).Contains(word, StringComparison.Ordinal));
        var line = ask == null ? null : string.Concat(said).Split('\n')
            .Where(each => each.Normalize(NormalizationForm.FormKC).ToLowerInvariant().Contains(ask, StringComparison.Ordinal))
            .FirstOrDefault(each => Fold(each).Contains(ask, StringComparison.Ordinal));
        var runes = string.Concat(line).EnumerateRunes().Select(rune => rune.ToString()).ToList();
        var from = line == null ? 0 : Math.Max(0, runes.SelectMany((one, index) => Enumerable.Repeat(index, Fold(one).Length)).ElementAt(Fold(line).IndexOf(ask!, StringComparison.Ordinal)) - 8);

        return (from > 0 ? "…" : string.Empty) + string.Concat(runes.Skip(from));
    }

    /// <summary>標出來：把一段字裡符合搜尋的地方標起來</summary>
    public static IHtmlContent Marked(this IHtmlHelper _, string? text, string? find)
    {
        var runes = string.Concat(text).EnumerateRunes().Select(rune => rune.ToString()).ToList();
        var low = Fold(text);
        var at = runes.SelectMany((one, index) => Enumerable.Repeat(index, Fold(one).Length)).ToList();
        var hit = Words(find).SelectMany(word => Enumerable.Range(0, Math.Max(0, low.Length - word.Length + 1)).Where(start => string.CompareOrdinal(low, start, word, 0, word.Length) == 0)
            .SelectMany(start => Enumerable.Range(start, word.Length))).Select(step => at[step]).ToHashSet();

        return Enumerable.Range(0, runes.Count + 1).Aggregate(new HtmlContentBuilder(), (all, index) =>
        {
            all.AppendHtml(hit.Contains(index) == hit.Contains(index - 1) ? string.Empty : hit.Contains(index) ? "<mark>" : "</mark>");
            all.Append(index < runes.Count ? runes[index] : string.Empty);
            return all;
        });
    }
}

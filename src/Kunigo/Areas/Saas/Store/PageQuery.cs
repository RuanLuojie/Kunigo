using System.Linq.Expressions;
using System.Reflection;
using Microsoft.EntityFrameworkCore;

namespace Kunigo.Areas.Saas.Store;

/// <summary>公版的頁查一支 vw_ 的共用做法：每一個條件都對得上的列，照指定的欄排好，只拿其中一頁；一共幾筆由資料庫數</summary>
public static class PageQuery
{
    /// <summary>ILIKE：查詢區打的字不分大小寫比包含</summary>
    private static readonly MethodInfo Like =
        typeof(NpgsqlDbFunctionsExtensions).GetMethod(nameof(NpgsqlDbFunctionsExtensions.ILike), [typeof(DbFunctions), typeof(string), typeof(string), typeof(string)])!;

    /// <summary>字的先後：資料庫照它自己的排序比</summary>
    private static readonly MethodInfo Compare = typeof(string).GetMethod(nameof(string.Compare), [typeof(string), typeof(string)])!;

    /// <summary>可排序的型別：能拿來排序、比先後的欄的型別</summary>
    private static readonly Type[] Ordered = [typeof(string), typeof(int?), typeof(long?), typeof(DateTime?), typeof(Guid?)];

    /// <summary>查：條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁；last 是拿最後面的幾筆，seek 有值時從那一筆拿到最後</summary>
    public static Found<TRow> Find<TRow>(IQueryable<TRow> source, Search search, Expression<Func<TRow, TRow>>? shape = null) where TRow : class
    {
        var only = shape ?? (one => one);
        var row = Expression.Parameter(typeof(TRow), "row");
        var id = typeof(TRow).GetProperty("id")!;
        var rows = search.terms.Aggregate(source, (all, term) => all.Where(Match<TRow>(row, term)));

        var asked = typeof(TRow).GetProperties().FirstOrDefault(one => one.Name == search.sort && Ordered.Contains(one.PropertyType));
        var column = asked ?? typeof(TRow).GetProperty("position") ?? id;
        var desc = asked != null && search.desc;
        var sorted = Order(Order(rows, row, column, desc, "OrderBy"), row, id, false, "ThenBy");

        var take = Math.Max(search.take, 1);
        var key = Parse(id.PropertyType, search.seek);
        var sought = key == null ? null : rows.Where(Expression.Lambda<Func<TRow, bool>>(Expression.Equal(Expression.Property(row, id), Value(id.PropertyType, key)), row)).FirstOrDefault();
        var place = int.MaxValue;

        if (sought != null)
        {
            var value = column.GetValue(sought);
            var member = Expression.Property(row, column);
            var empty = Expression.Equal(member, Expression.Constant(null, column.PropertyType));
            var earlier = id.PropertyType == typeof(string)
                ? Expression.LessThan(Expression.Call(Compare, Expression.Property(row, id), Value(id.PropertyType, key)), Expression.Constant(0))
                : Expression.LessThan(Expression.Property(row, id), Value(id.PropertyType, key));
            var held = Value(column.PropertyType, value);
            var same = Expression.Equal(member, held);
            var text = column.PropertyType == typeof(string);
            var order = Expression.Call(Compare, text ? member : Expression.Constant(""), text ? held : Expression.Constant(""));
            var less = text ? Expression.LessThan(order, Expression.Constant(0)) : Expression.LessThan(member, held);
            var more = text ? Expression.GreaterThan(order, Expression.Constant(0)) : Expression.GreaterThan(member, held);
            var body = (value == null, desc) switch
            {
                (true, false) => Expression.OrElse(Expression.Not(empty), Expression.AndAlso(empty, earlier)),
                (true, true) => Expression.AndAlso(empty, earlier),
                (false, false) => Expression.OrElse(less, Expression.AndAlso(same, earlier)),
                (false, true) => Expression.OrElse(Expression.OrElse(empty, more), Expression.AndAlso(same, earlier)),
            };
            place = rows.Count(Expression.Lambda<Func<TRow, bool>>(body, row));
        }

        var skip = search.last ? Math.Max(Math.Min(rows.Count() - take, place), 0)
            : sought == null ? Math.Max(search.skip, 0) : place / take * take;

        var page = (search.last ? sorted.Skip(skip) : sorted.Skip(skip).Take(take)).Select(only).ToList();

        return new Found<TRow>
        {
            rows = page,
            total = search.last || (page.Count < take && (page.Count > 0 || skip == 0)) ? skip + page.Count : rows.Count(),
            skip = skip,
            take = take,
            seen = string.IsNullOrEmpty(search.seek) || sought != null,
        };
    }

    /// <summary>查一列：每一個條件都對得上的那一列；沒有是空的</summary>
    public static TRow? First<TRow>(IQueryable<TRow> source, IReadOnlyList<Term> terms, Expression<Func<TRow, TRow>>? shape = null) where TRow : class
    {
        var row = Expression.Parameter(typeof(TRow), "row");

        return terms.Aggregate(source, (all, term) => all.Where(Match<TRow>(row, term))).Select(shape ?? (one => one)).FirstOrDefault();
    }

    #region 把條件接成查詢

    /// <summary>照一欄排：how 是 OrderBy 或 ThenBy，由大到小時後面接 Descending</summary>
    private static IQueryable<TRow> Order<TRow>(IQueryable<TRow> rows, ParameterExpression row, PropertyInfo column, bool desc, string how) =>
        rows.Provider.CreateQuery<TRow>(Expression.Call(typeof(Queryable), desc ? how + "Descending" : how,
            [typeof(TRow), column.PropertyType], rows.Expression, Expression.Quote(Expression.Lambda(Expression.Property(row, column), row))));

    /// <summary>轉型：查詢區送來的字換成那一欄的型別；換不了是空的</summary>
    private static object? Parse(Type type, string? text) => type switch
    {
        _ when string.IsNullOrEmpty(text) => null,
        _ when type == typeof(string) => text,
        _ when type == typeof(int?) => int.TryParse(text, out var number) ? number : null,
        _ when type == typeof(long?) => long.TryParse(text, out var number) ? number : null,
        _ when type == typeof(Guid?) => Guid.TryParse(text, out var guid) ? guid : null,
        _ when type == typeof(bool?) => bool.TryParse(text, out var flag) ? flag : null,
        _ => null,
    };

    /// <summary>參數：一個值包成查詢的參數，不寫進 SQL 文字</summary>
    private static Expression Value(Type type, object? value)
    {
        var box = Activator.CreateInstance(typeof(Box<>).MakeGenericType(type))!;
        box.GetType().GetProperty(nameof(Box<int>.value))!.SetValue(box, value);
        return Expression.Property(Expression.Constant(box), nameof(Box<int>.value));
    }

    /// <summary>一個條件：has 是包含這段字（不分大小寫），lacks 是不包含（沒有值也算），is 是一樣，not 是不一樣（沒有值也算），in 是用空白隔開的幾個值裡的一個（字、編號都行），least 是這個數以上，most 是這個數以下（只有數字的欄）；數字、識別碼、是否的欄只有一樣和幾個值裡的一個；欄名不認得、值換不成那一欄的型別，就一列都對不上</summary>
    private static Expression<Func<TRow, bool>> Match<TRow>(ParameterExpression row, Term term)
    {
        var value = string.Concat(term.value);
        var column = typeof(TRow).GetProperty(term.field);
        var text = column?.PropertyType == typeof(string);
        var held = column == null || text ? null : Parse(column.PropertyType, value);

        var like = !text ? null : Expression.Call(Like, Expression.Constant(EF.Functions), Expression.Property(row, column!),
            Value(typeof(string), "%" + value.Replace("\\", "\\\\").Replace("%", "\\%").Replace("_", "\\_") + "%"), Expression.Constant("\\"));

        var body = (text, held != null, term.how) switch
        {
            (true, _, "has") => like!,
            (true, _, "lacks") => Expression.OrElse(Expression.Equal(Expression.Property(row, column!), Expression.Constant(null, typeof(string))), Expression.Not(like!)),
            (_, _, "in") when column != null => value.Split(' ', StringSplitOptions.RemoveEmptyEntries)
                .Select(one => Parse(column.PropertyType, one)).OfType<object>()
                .Select(one => (Expression)Expression.Equal(Expression.Property(row, column), Value(column.PropertyType, one)))
                .Aggregate((Expression)Expression.Constant(false), Expression.OrElse),
            (true, _, "not") => Expression.OrElse(
                Expression.Equal(Expression.Property(row, column!), Expression.Constant(null, typeof(string))),
                Expression.NotEqual(Expression.Property(row, column!), Value(typeof(string), value))),
            (true, _, _) => Expression.Equal(Expression.Property(row, column!), Value(typeof(string), value)),
            (_, true, "least") => Expression.GreaterThanOrEqual(Expression.Property(row, column!), Value(column!.PropertyType, held)),
            (_, true, "most") => Expression.LessThanOrEqual(Expression.Property(row, column!), Value(column!.PropertyType, held)),
            (_, true, _) => Expression.Equal(Expression.Property(row, column!), Value(column!.PropertyType, held)),
            _ => (Expression)Expression.Constant(false),
        };

        return Expression.Lambda<Func<TRow, bool>>(body, row);
    }

    #endregion

    #region 模型

    /// <summary>查詢要的：條件、排序、哪一頁</summary>
    public class Search
    {
        /// <summary>條件：每一個都要對得上</summary>
        public List<Term> terms { get; set; } = [];

        /// <summary>排序欄：照哪一欄排（那支 vw_ 的欄名）；空的照 vw_ 排好的順序（position）</summary>
        public string? sort { get; set; }

        /// <summary>由大到小：是不是倒過來排</summary>
        public bool desc { get; set; }

        /// <summary>從第幾筆：這一頁從第幾筆開始（第一筆是 0）</summary>
        public int skip { get; set; }

        /// <summary>拿幾筆：這一頁拿幾筆</summary>
        public int take { get; set; } = 10;

        /// <summary>要找的那一筆的編號：有值時改拿它所在的那一頁</summary>
        public string? seek { get; set; }

        /// <summary>最後面的：是不是拿最後面的那幾筆</summary>
        public bool last { get; set; }
    }

    /// <summary>條件：查詢區的一格</summary>
    public class Term
    {
        /// <summary>欄：哪一欄（那支 vw_ 的欄名）</summary>
        public string field { get; set; } = string.Empty;

        /// <summary>怎麼比：has 包含、lacks 不包含、is 一樣、not 不一樣、in 幾個值裡的一個（用空白隔開）、least 這個數以上、most 這個數以下</summary>
        public string how { get; set; } = "is";

        /// <summary>值：比什麼</summary>
        public string value { get; set; } = string.Empty;
    }

    /// <summary>查到的：其中一頁，和一共幾筆</summary>
    public class Found<TRow>
    {
        /// <summary>這一頁：這一頁的列</summary>
        public List<TRow> rows { get; set; } = [];

        /// <summary>總筆數：對得上條件的一共幾筆</summary>
        public int total { get; set; }

        /// <summary>從第幾筆：這一頁從第幾筆開始</summary>
        public int skip { get; set; }

        /// <summary>一頁幾筆：這一頁最多幾筆</summary>
        public int take { get; set; }

        /// <summary>找得到：要找的那一筆對不對得上條件；沒有要找哪一筆時是 true</summary>
        public bool seen { get; set; } = true;
    }

    /// <summary>包起來的值：讓查詢把值當參數送，不寫進 SQL 文字</summary>
    private sealed class Box<T>
    {
        /// <summary>值：要當參數送的那個值</summary>
        public T? value { get; set; }
    }

    #endregion
}

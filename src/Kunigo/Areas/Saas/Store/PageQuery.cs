using System.Linq.Expressions;
using System.Reflection;
using Microsoft.EntityFrameworkCore;

namespace Kunigo.Areas.Saas.Store;

/// <summary>公版的頁查一支 vw_ 的共用做法：每一個條件都對得上的列，照指定的欄排好，只拿其中一頁；一共幾筆由資料庫數</summary>
/// <remarks>那支 vw_ 要有 id 欄；同樣的值照 id 排，每次的順序一樣。</remarks>
public static class PageQuery
{
    /// <summary>ILIKE：不分大小寫的包含</summary>
    private static readonly MethodInfo Like =
        typeof(NpgsqlDbFunctionsExtensions).GetMethod(nameof(NpgsqlDbFunctionsExtensions.ILike), [typeof(DbFunctions), typeof(string), typeof(string)])!;

    /// <summary>字的先後：資料庫照它自己的排序比</summary>
    private static readonly MethodInfo Compare = typeof(string).GetMethod(nameof(string.Compare), [typeof(string), typeof(string)])!;

    /// <summary>能拿來排序、比先後的欄的型別</summary>
    private static readonly Type[] Ordered = [typeof(string), typeof(int?), typeof(long?), typeof(DateTime?), typeof(Guid?)];

    /// <summary>查：條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁</summary>
    /// <typeparam name="TRow">那支 vw_ 的一列</typeparam>
    /// <param name="source">那支 vw_</param>
    /// <param name="search">條件、排序、哪一頁</param>
    /// <param name="shape">只讀哪幾欄：條件、排序照整支 vw_ 比，讀回來的只有這幾欄；沒給就整列讀</param>
    public static Found<TRow> Find<TRow>(IQueryable<TRow> source, Search search, Expression<Func<TRow, TRow>>? shape = null) where TRow : class
    {
        var only = shape ?? (one => one);
        var row = Expression.Parameter(typeof(TRow), "row");
        var id = typeof(TRow).GetProperty("id")!;
        var rows = search.terms.Aggregate(source, (all, term) => all.Where(Match<TRow>(row, term)));
        var total = rows.Count();

        // 照哪一欄排：欄名不認得就照編號；同樣的值照編號排
        var column = typeof(TRow).GetProperties().FirstOrDefault(one => one.Name == search.sort && Ordered.Contains(one.PropertyType)) ?? id;
        var sorted = Order(Order(rows, row, column, search.desc, "OrderBy"), row, id, false, "ThenBy");

        // 要找的那一筆：排在它前面的有幾筆由資料庫數，換算成它那一頁從第幾筆開始；對不上條件就留在原本那一頁
        var take = Math.Max(search.take, 1);
        var sought = new[] { Parse(id.PropertyType, search.seek) }.Where(one => one != null)
            .SelectMany(one => rows.Where(Expression.Lambda<Func<TRow, bool>>(Expression.Equal(Expression.Property(row, id), Value(id.PropertyType, one)), row)).Select(only).ToList())
            .ToList();
        var skip = sought.Select(one => rows.Count(Before<TRow>(row, column, id, search.desc, column.GetValue(one), id.GetValue(one))) / take * take)
            .DefaultIfEmpty(Math.Max(search.skip, 0)).First();

        return new Found<TRow>
        {
            rows = [.. sorted.Skip(skip).Take(take).Select(only)],
            total = total,
            skip = skip,
            seen = string.IsNullOrEmpty(search.seek) || sought.Count > 0,
        };
    }

    #region 把條件接成查詢

    /// <summary>照一欄排：how 是 OrderBy 或 ThenBy，由大到小時後面接 Descending</summary>
    /// <typeparam name="TRow">那支 vw_ 的一列</typeparam>
    /// <param name="rows">要排的列</param>
    /// <param name="row">查詢裡代表一列的那個參數</param>
    /// <param name="column">照哪一欄</param>
    /// <param name="desc">是不是由大到小</param>
    /// <param name="how">OrderBy、ThenBy</param>
    private static IQueryable<TRow> Order<TRow>(IQueryable<TRow> rows, ParameterExpression row, PropertyInfo column, bool desc, string how) =>
        rows.Provider.CreateQuery<TRow>(Expression.Call(typeof(Queryable), how + new[] { "", "Descending" }[Convert.ToInt32(desc)],
            [typeof(TRow), column.PropertyType], rows.Expression, Expression.Quote(Expression.Lambda(Expression.Property(row, column), row))));

    /// <summary>一段字換成那一欄的型別的值；換不了是空的</summary>
    /// <param name="type">欄的型別</param>
    /// <param name="text">字</param>
    private static object? Parse(Type type, string? text) => type switch
    {
        _ when string.IsNullOrEmpty(text) => null,
        _ when type == typeof(string) => text,
        _ when type == typeof(int?) => int.TryParse(text, out var number) ? number : null,
        _ when type == typeof(long?) => long.TryParse(text, out var number) ? number : null,
        _ when type == typeof(Guid?) => Guid.TryParse(text, out var guid) ? guid : null,
        _ => null,
    };

    /// <summary>一個值包成查詢的參數（不寫進 SQL 文字裡）</summary>
    /// <param name="type">值的型別</param>
    /// <param name="value">值</param>
    private static Expression Value(Type type, object? value)
    {
        var box = Activator.CreateInstance(typeof(Box<>).MakeGenericType(type))!;
        box.GetType().GetProperty(nameof(Box<int>.value))!.SetValue(box, value);
        return Expression.Property(Expression.Constant(box), nameof(Box<int>.value));
    }

    /// <summary>一個條件：has 是包含這段字（不分大小寫），is 是一樣，not 是不一樣（沒有值也算）；數字、識別碼的欄只有一樣；欄名不認得、值換不成那一欄的型別，就一列都對不上</summary>
    /// <typeparam name="TRow">那支 vw_ 的一列</typeparam>
    /// <param name="row">查詢裡代表一列的那個參數</param>
    /// <param name="term">哪一欄、怎麼比、比什麼</param>
    private static Expression<Func<TRow, bool>> Match<TRow>(ParameterExpression row, Term term)
    {
        var column = typeof(TRow).GetProperty(term.field);
        var text = column?.PropertyType == typeof(string);
        var held = column == null || text ? null : Parse(column.PropertyType, term.value);

        var body = (text, held != null, term.how) switch
        {
            (true, _, "has") => Expression.Call(Like, Expression.Constant(EF.Functions), Expression.Property(row, column!),
                Value(typeof(string), "%" + term.value.Replace("\\", "\\\\").Replace("%", "\\%").Replace("_", "\\_") + "%")),
            (true, _, "not") => Expression.OrElse(
                Expression.Equal(Expression.Property(row, column!), Expression.Constant(null, typeof(string))),
                Expression.NotEqual(Expression.Property(row, column!), Value(typeof(string), term.value))),
            (true, _, _) => Expression.Equal(Expression.Property(row, column!), Value(typeof(string), term.value)),
            (_, true, _) => Expression.Equal(Expression.Property(row, column!), Value(column!.PropertyType, held)),
            _ => (Expression)Expression.Constant(false),
        };

        return Expression.Lambda<Func<TRow, bool>>(body, row);
    }

    /// <summary>排在某一筆前面的列：照同一欄、同一個方向比，值一樣的比編號（資料庫的排法：由小到大時沒有值的排最後，由大到小時排最前）</summary>
    /// <typeparam name="TRow">那支 vw_ 的一列</typeparam>
    /// <param name="row">查詢裡代表一列的那個參數</param>
    /// <param name="column">照哪一欄排</param>
    /// <param name="id">編號那一欄</param>
    /// <param name="desc">是不是由大到小</param>
    /// <param name="value">那一筆在這一欄的值</param>
    /// <param name="key">那一筆的編號</param>
    private static Expression<Func<TRow, bool>> Before<TRow>(ParameterExpression row, PropertyInfo column, PropertyInfo id, bool desc, object? value, object? key)
    {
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

        return Expression.Lambda<Func<TRow, bool>>(body, row);
    }

    #endregion

    #region 模型

    /// <summary>查詢要的：條件、排序、哪一頁</summary>
    public class Search
    {
        /// <summary>每一個條件都要對得上</summary>
        public List<Term> terms { get; set; } = [];

        /// <summary>照哪一欄排（那支 vw_ 的欄名）；空的照編號</summary>
        public string? sort { get; set; }

        /// <summary>是不是由大到小</summary>
        public bool desc { get; set; }

        /// <summary>從第幾筆開始（第一筆是 0）</summary>
        public int skip { get; set; }

        /// <summary>拿幾筆</summary>
        public int take { get; set; } = 10;

        /// <summary>要找的那一筆的編號：有值時改拿它所在的那一頁</summary>
        public string? seek { get; set; }
    }

    /// <summary>一個條件</summary>
    public class Term
    {
        /// <summary>哪一欄（那支 vw_ 的欄名）</summary>
        public string field { get; set; } = string.Empty;

        /// <summary>怎麼比：has 包含、is 一樣、not 不一樣</summary>
        public string how { get; set; } = "is";

        /// <summary>比什麼</summary>
        public string value { get; set; } = string.Empty;
    }

    /// <summary>查到的：其中一頁，和一共幾筆</summary>
    /// <typeparam name="TRow">那支 vw_ 的一列</typeparam>
    public class Found<TRow>
    {
        /// <summary>這一頁的列</summary>
        public List<TRow> rows { get; set; } = [];

        /// <summary>對得上條件的一共幾筆</summary>
        public int total { get; set; }

        /// <summary>這一頁從第幾筆開始</summary>
        public int skip { get; set; }

        /// <summary>要找的那一筆對不對得上條件；沒有要找哪一筆時是 true</summary>
        public bool seen { get; set; } = true;
    }

    /// <summary>包一個值，查詢把它當參數送</summary>
    /// <typeparam name="T">值的型別</typeparam>
    private sealed class Box<T>
    {
        /// <summary>值</summary>
        public T? value { get; set; }
    }

    #endregion
}

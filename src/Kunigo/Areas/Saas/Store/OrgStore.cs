using System.Linq.Expressions;
using System.Reflection;
using Microsoft.EntityFrameworkCore;
using Models.Access;
using Models.Person;
using principal = Models.Person.principal;

namespace Kunigo.Areas.Saas.Store;

/// <summary>組織與人員唯一碰資料庫的型別：讀 person 庫的 vw_principal，寫 principal；加入碼叫 access 庫的函式發</summary>
/// <remarks>條件、排序、換頁、數筆數都交給資料庫算，這裡只把條件接成查詢；一次只拿要的那一頁。
/// 看得到哪幾列由資料庫的 Row-Level Security 決定。</remarks>
public class OrgStore(PersonDbContext person, AccessDbContext access)
{
    #region 專用查詢方法

    /// <summary>單一：編號指到的那一列；沒有是空的</summary>
    /// <param name="id">那一列的編號</param>
    public vw_principal? QueryPrincipalItem(int id) =>
        person.vw_principals.FirstOrDefault(row => row.id == id);

    /// <summary>列表：對得上每一個條件的列，照指定的欄排好，只拿其中一頁；一共幾筆由資料庫數</summary>
    /// <param name="search">條件、排序、從第幾筆拿幾筆；seek 有值時改拿那一筆所在的那一頁</param>
    public Found QueryPrincipalItems(Search search)
    {
        var rows = search.terms.Aggregate(person.vw_principals.AsQueryable(), (all, term) => all.Where(Match(term)));
        var total = rows.Count();

        // 照哪一欄排：欄名不認得就照編號；同樣的值照編號排，每次的順序一樣
        var column = Sortable(search.sort) ?? typeof(vw_principal).GetProperty(nameof(vw_principal.id))!;
        var key = Expression.Lambda(Expression.Property(Row, column), Row);
        var sorted = (IOrderedQueryable<vw_principal>)rows.Provider.CreateQuery<vw_principal>(Expression.Call(
            typeof(Queryable), search.desc ? nameof(Queryable.OrderByDescending) : nameof(Queryable.OrderBy),
            [typeof(vw_principal), column.PropertyType], rows.Expression, Expression.Quote(key)));

        // 要找的那一筆：排在它前面的有幾筆由資料庫數，換算成它那一頁從第幾筆開始；對不上條件就留在原本那一頁
        var take = Math.Max(search.take, 1);
        var sought = rows.Where(row => row.id == search.seek).ToList();
        var skip = sought.Select(one => rows.Count(Before(column, search.desc, column.GetValue(one), one.id ?? 0)) / take * take)
            .DefaultIfEmpty(Math.Max(search.skip, 0)).First();

        return new Found
        {
            rows = [.. sorted.ThenBy(row => row.id).Skip(skip).Take(take)],
            total = total,
            skip = skip,
            seen = search.seek == null || sought.Count > 0,
        };
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>principal 的寫入：編號是 0 的新增，有編號的換成送來的值</summary>
    /// <remarks>只換人填的欄位（名稱、英文全名、說明、屬於誰、負責人、本人信箱、給它的功能、網域）；
    /// 資料庫自己寫的欄位（AD、公司信箱、密碼的印鑑樣本、信的編號、建立時間）不換。</remarks>
    /// <param name="rows">要寫的每一列</param>
    public void InsertPrincipalList(IReadOnlyList<principal> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = person.principals.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，資料庫自己寫的欄位不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            var entry = person.Entry(pair.Held);
            entry.CurrentValues.SetValues(pair.Sent);
            entry.Properties.Where(one => !Typed.Contains(one.Metadata.Name)).ToList().ForEach(one => one.IsModified = false);
        });

        // 編號是 0 的是新的
        person.principals.AddRange(rows.Where(row => row.id == 0));

        person.SaveChanges();
    }

    /// <summary>principal 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeletePrincipalList(IReadOnlyList<int> ids) =>
        person.principals.Where(row => ids.Contains(row.id)).ExecuteDelete();

    /// <summary>加入碼的寫入：叫 access 庫的函式發一組新的給這個人，舊的、還沒用過的一起失效；回傳加入碼本身，只有這一次拿得到</summary>
    /// <param name="ownerNo">那個人的 AD</param>
    /// <param name="expires">到期時間；空的是不會過期</param>
    public string InsertJoinCode(string ownerNo, DateTime? expires) =>
        access.Database.SqlQuery<string>($"SELECT access_key.issue_join_code({ownerNo}, {expires}::timestamptz) AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 把條件接成查詢

    /// <summary>人填的欄位：修改時只換這幾欄</summary>
    private static readonly HashSet<string> Typed =
    [
        nameof(principal.name), nameof(principal.english_name), nameof(principal.description), nameof(principal.parent_nos),
        nameof(principal.manager_nos), nameof(principal.forward_to), nameof(principal.asset_codes), nameof(principal.domain),
    ];

    /// <summary>查詢裡代表一列的那個參數</summary>
    private static readonly ParameterExpression Row = Expression.Parameter(typeof(vw_principal), "row");

    /// <summary>ILIKE：不分大小寫的包含</summary>
    private static readonly MethodInfo Like =
        typeof(NpgsqlDbFunctionsExtensions).GetMethod(nameof(NpgsqlDbFunctionsExtensions.ILike), [typeof(DbFunctions), typeof(string), typeof(string)])!;

    /// <summary>字的先後：資料庫照它自己的排序比</summary>
    private static readonly MethodInfo Compare = typeof(string).GetMethod(nameof(string.Compare), [typeof(string), typeof(string)])!;

    /// <summary>一個值包成查詢的參數（不寫進 SQL 文字裡）</summary>
    /// <param name="type">值的型別</param>
    /// <param name="value">值</param>
    private static Expression Value(Type type, object? value)
    {
        var box = Activator.CreateInstance(typeof(Box<>).MakeGenericType(type))!;
        box.GetType().GetProperty(nameof(Box<int>.value))!.SetValue(box, value);
        return Expression.Property(Expression.Constant(box), nameof(Box<int>.value));
    }

    /// <summary>能拿來排序的欄：vw_principal 上的字、數字、時間欄；不認得是空的</summary>
    /// <param name="name">欄名</param>
    private static PropertyInfo? Sortable(string? name) =>
        typeof(vw_principal).GetProperties().FirstOrDefault(one => one.Name == name && new[] { typeof(string), typeof(int?), typeof(DateTime?) }.Contains(one.PropertyType));

    /// <summary>一個條件：has 是包含這段字（不分大小寫），is 是一樣，not 是不一樣（沒有值也算）；數字欄只有一樣；欄名不認得就一列都對不上</summary>
    /// <param name="term">哪一欄、怎麼比、比什麼</param>
    private static Expression<Func<vw_principal, bool>> Match(Term term)
    {
        var column = typeof(vw_principal).GetProperty(term.field);
        var text = column?.PropertyType == typeof(string);
        var number = column?.PropertyType == typeof(int?) && int.TryParse(term.value, out _);
        var none = Expression.Constant(false);

        var body = (text, number, term.how) switch
        {
            (true, _, "has") => Expression.Call(Like, Expression.Constant(EF.Functions), Expression.Property(Row, column!),
                Value(typeof(string), "%" + term.value.Replace("\\", "\\\\").Replace("%", "\\%").Replace("_", "\\_") + "%")),
            (true, _, "not") => Expression.OrElse(
                Expression.Equal(Expression.Property(Row, column!), Expression.Constant(null, typeof(string))),
                Expression.NotEqual(Expression.Property(Row, column!), Value(typeof(string), term.value))),
            (true, _, _) => Expression.Equal(Expression.Property(Row, column!), Value(typeof(string), term.value)),
            (_, true, _) => Expression.Equal(Expression.Property(Row, column!), Value(typeof(int?), int.Parse(term.value))),
            _ => (Expression)none,
        };

        return Expression.Lambda<Func<vw_principal, bool>>(body, Row);
    }

    /// <summary>排在某一筆前面的列：照同一欄、同一個方向比，值一樣的比編號（資料庫的排法：由小到大時沒有值的排最後，由大到小時排最前）</summary>
    /// <param name="column">照哪一欄排</param>
    /// <param name="desc">是不是由大到小</param>
    /// <param name="value">那一筆在這一欄的值</param>
    /// <param name="id">那一筆的編號</param>
    private static Expression<Func<vw_principal, bool>> Before(PropertyInfo column, bool desc, object? value, int id)
    {
        var member = Expression.Property(Row, column);
        var empty = Expression.Equal(member, Expression.Constant(null, column.PropertyType));
        var earlier = Expression.LessThan(Expression.Property(Row, nameof(vw_principal.id)), Value(typeof(int?), id));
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

        return Expression.Lambda<Func<vw_principal, bool>>(body, Row);
    }

    #endregion

    #region 模型

    /// <summary>查詢要的：條件、排序、哪一頁</summary>
    public class Search
    {
        /// <summary>每一個條件都要對得上</summary>
        public List<Term> terms { get; set; } = [];

        /// <summary>照哪一欄排（vw_principal 的欄名）；空的照編號</summary>
        public string? sort { get; set; }

        /// <summary>是不是由大到小</summary>
        public bool desc { get; set; }

        /// <summary>從第幾筆開始（第一筆是 0）</summary>
        public int skip { get; set; }

        /// <summary>拿幾筆</summary>
        public int take { get; set; } = 10;

        /// <summary>要找的那一筆的編號：有值時改拿它所在的那一頁</summary>
        public int? seek { get; set; }
    }

    /// <summary>一個條件</summary>
    public class Term
    {
        /// <summary>哪一欄（vw_principal 的欄名）</summary>
        public string field { get; set; } = string.Empty;

        /// <summary>怎麼比：has 包含、is 一樣、not 不一樣</summary>
        public string how { get; set; } = "is";

        /// <summary>比什麼</summary>
        public string value { get; set; } = string.Empty;
    }

    /// <summary>查到的：其中一頁，和一共幾筆</summary>
    public class Found
    {
        /// <summary>這一頁的列</summary>
        public List<vw_principal> rows { get; set; } = [];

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

using System.Net;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Models.Shared;

namespace Kunigo.Security.Door;

/// <summary>大門資料：從資料庫認訪客、認網址，記檢查網域的結果</summary>
public class DoorStore(SharedDbContext db, IMemoryCache cache)
{
    /// <summary>記得多久：同一個訪客在這段時間內不重問資料庫</summary>
    private static readonly TimeSpan Keep = TimeSpan.FromSeconds(30);

    #region 專用查詢方法

    /// <summary>訪客：這一路上哪一個是訪客、哪一國、Cloudflare 帶來的線索能不能信</summary>
    public DoorLogic.Visitor QueryVisitorItem(IPAddress[] chain, string? mark) =>
        cache.GetOrCreate((nameof(QueryVisitorItem), string.Join(',', chain.AsEnumerable()), mark), entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = Keep;

            return db.Database.SqlQuery<DoorLogic.Visitor>($"SELECT ip, country, by_cloudflare FROM ip_range.visitor({chain}, {mark})").AsEnumerable().First();
        })!;

    /// <summary>網址：打不打得開站台、http 還是 https</summary>
    public DoorLogic.Address QueryAddressItem(string host) =>
        db.Database.SqlQuery<DoorLogic.Address>($"SELECT opens, scheme, site FROM brand.door({host})").AsEnumerable().First();

    /// <summary>登入時要檢查的網址：這一次登入還沒檢查過的站台網址</summary>
    public string? QueryDueItem() =>
        db.Database.SqlQuery<string?>($"SELECT brand.due_address() AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 基本 CRUD 操作

    /// <summary>開始檢查網域：寫一列，拿回這一次檢查的代碼</summary>
    public string InsertAsk(string? address) =>
        db.Database.SqlQuery<string>($"SELECT brand.ask_address({address}) AS \"Value\"").AsEnumerable().First();

    /// <summary>檢查網域的結果：那一次請求走到站台了，寫一列</summary>
    public void InsertHeard(string? code, string host, IPAddress? ip) =>
        db.Database.ExecuteSql($"SELECT brand.hear_address({code}, {host}, {ip})");

    /// <summary>登入頁：登入頁在哪一個路徑，換了才多寫一列</summary>
    public void InsertLogin(string path) =>
        db.Database.ExecuteSql($"SELECT firewall.set_login({path})");

    /// <summary>自己這一台的位址：整批換成這一次啟動的</summary>
    public void InsertLocal(IPNetwork[] ranges) =>
        db.Database.ExecuteSql($"SELECT ip_range.set_local({ranges})");

    #endregion
}

using System.Net;

namespace Kunigo.Security.Door;

/// <summary>大門邏輯：認出訪客，決定他打的網域打不打得開站台，檢查網域有沒有接對</summary>
public class DoorLogic(DoorStore store)
{
    /// <summary>認訪客：讓紀錄和防火牆拿到真的那一個訪客</summary>
    public Visitor Know(IPAddress[] chain, string? mark) => store.QueryVisitorItem(chain, mark);

    /// <summary>認網址：讓大門知道這個網域打不打得開站台、用的是 http 還是 https</summary>
    public Address Check(string host) => store.QueryAddressItem(host);

    /// <summary>開始檢查：讓改站台網址的人、登入的管理員的瀏覽器拿到這一次檢查的代碼</summary>
    public string Ask(string? address) => store.InsertAsk(address);

    /// <summary>檢查走到了：記下那一次請求帶來的網域和認出來的訪客</summary>
    public void Hear(string? code, string host, IPAddress? ip) => store.InsertHeard(code, host, ip);

    /// <summary>登入時要檢查的：這一次登入還沒檢查過的站台網址</summary>
    public string? Due() => store.QueryDueItem();

    /// <summary>記登入頁：讓 Cloudflare 的速率限制知道要看哪一個路徑</summary>
    public void Mark(string path) => store.InsertLogin(path);

    /// <summary>記自己這一台：讓防火牆不把自己這一台的位址當成訪客</summary>
    public void Settle(IPNetwork[] ranges) => store.InsertLocal(ranges);

    #region 模型

    /// <summary>訪客：這一次請求是誰送的</summary>
    public class Visitor
    {
        /// <summary>IP：訪客的 IP</summary>
        public IPAddress ip { get; set; } = IPAddress.None;

        /// <summary>國家：ISO 兩碼；查不到是空的</summary>
        public string? country { get; set; }

        /// <summary>經過 Cloudflare：Cloudflare 帶來的線索能不能信</summary>
        public bool by_cloudflare { get; set; }
    }

    /// <summary>網址：訪客打在網址列上的那一個，對上站台網址的結果</summary>
    public class Address
    {
        /// <summary>打得開：這個網域打不打得開站台</summary>
        public bool opens { get; set; }

        /// <summary>http 或 https：訪客用的是哪一種</summary>
        public string scheme { get; set; } = Uri.UriSchemeHttp;

        /// <summary>站台網址：這個網域就是站台網址的那一個時，或打不開時要去的那一個；其他是空的</summary>
        public string? site { get; set; }
    }

    #endregion
}

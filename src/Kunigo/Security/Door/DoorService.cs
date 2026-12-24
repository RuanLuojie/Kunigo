using System.Net;

namespace Kunigo.Security.Door;

/// <summary>大門傳遞：把請求帶來的位址、網域交給大門邏輯</summary>
public class DoorService(DoorLogic logic)
{
    /// <summary>最多幾站：一路上的位址只看最靠近站台的這幾個</summary>
    private const int Hops = 10;

    #region 大門

    /// <summary>認訪客：這一次請求是誰送的</summary>
    public DoorLogic.Visitor LoadVisitor(string? forwarded, string? mark) =>
        logic.Know([.. string.Concat(forwarded).Split(',').Reverse().Take(Hops)
            .Select(text => IPEndPoint.TryParse(text.Trim(), out var one) ? one.Address.IsIPv4MappedToIPv6 ? one.Address.MapToIPv4() : one.Address : null)
            .TakeWhile(one => one != null).Reverse()!], mark);

    /// <summary>認網址：這個網域打不打得開站台</summary>
    public DoorLogic.Address LoadAddress(string host) => logic.Check(host);

    /// <summary>開始檢查網域：拿這一次檢查的代碼</summary>
    public string LoadAsk(string? address) => logic.Ask(address);

    /// <summary>檢查網域走到了：交出那一次請求帶來的網域和訪客</summary>
    public void SaveHeard(string? code, string host, IPAddress? ip) => logic.Hear(code, host, ip);

    /// <summary>登入時要檢查的網址：沒有要檢查的是空的</summary>
    public string? LoadDue() => logic.Due();

    /// <summary>記登入頁：登入頁在哪一個路徑</summary>
    public void SaveLogin(string path) => logic.Mark(path);

    /// <summary>記自己這一台：站台啟動時的那幾段位址</summary>
    public void SaveNear(IPNetwork[] ranges) => logic.Settle(ranges);

    #endregion
}

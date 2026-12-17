namespace Kunigo.Security.Ticket;

/// <summary>認人的傳遞：認人那一層收到的票根與 IP 交給 TicketLogic，結果原樣交回</summary>
/// <remarks>只傳資料：不碰資料庫也不碰 HttpContext。</remarks>
public class TicketService(TicketLogic logic)
{
    /// <summary>認人：票根加這一次的 IP 對到的那一位；對不到是零筆</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP（TicketLogic.Address 寫成的字）</param>
    public List<TicketLogic.Signed> LoadRecognized(string? secret, string address) =>
        logic.Recognized(secret, address);
}

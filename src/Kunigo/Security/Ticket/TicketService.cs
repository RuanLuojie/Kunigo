namespace Kunigo.Security.Ticket;

/// <summary>認人傳遞：把認人交給認人邏輯</summary>
public class TicketService(TicketLogic logic)
{
    /// <summary>認人：找出這台瀏覽器的那一位</summary>
    public TicketLogic.Signed? LoadRecognized() =>
        logic.Recognized();
}

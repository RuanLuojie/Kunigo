namespace Kunigo.MailJob.Mail;

/// <summary>Resend 的回覆：給寄信看 Resend 回了什麼</summary>
public class ResendReply
{
    /// <summary>狀態碼：Resend 回的 HTTP 狀態碼</summary>
    public int status_code { get; set; }

    /// <summary>內容：回的內容的 JSON 文字，寫進寄信的結果</summary>
    public string response { get; set; } = "null";
}

namespace Kunigo.MailJob.Mail;

/// <summary>寄一次的結果：寫進 mail 的 result</summary>
public class SendResult
{
    /// <summary>結果：sent 收下了、rejected 確定沒寄出、空的是不知道結果</summary>
    public string? outcome { get; set; }

    /// <summary>回覆碼：SMTP 的回覆碼或 HTTP 狀態碼，連不上是空的</summary>
    public int? status_code { get; set; }

    /// <summary>回的內容：寄件服務回的內容，JSON 文字</summary>
    public string response { get; set; } = "null";
}

namespace Kunigo.MailJob.Mail;

/// <summary>用一個寄件服務寄一封信的結果，照寄信的規則寫進 mail.mail 的 result</summary>
public class SendResult
{
    /// <summary>sent＝寄件服務收下了；rejected＝寄件服務回了錯或連不上，確定沒寄出；空的＝交出去之後不知道結果（不寫 result，過了時限由 vw_mail 列成不確定）</summary>
    public string? outcome { get; set; }

    /// <summary>寄件服務回的狀態碼：SMTP 的回覆碼或 HTTP 狀態碼；沒有回覆碼（例：連不上）是空的</summary>
    public int? status_code { get; set; }

    /// <summary>寄件服務回的內容，JSON 文字，原樣記下</summary>
    public string response { get; set; } = "null";
}

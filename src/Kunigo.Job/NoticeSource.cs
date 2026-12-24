namespace Kunigo.Job;

/// <summary>要聽的通知：哪一條連線的哪一個通道</summary>
public class NoticeSource
{
    /// <summary>連線字串：監聽用、不進連線池的那一條</summary>
    public string connection_string { get; set; } = string.Empty;

    /// <summary>身分：連上之後先執行、讓資料庫認得這支程式的那一句</summary>
    public string account_sql { get; set; } = string.Empty;

    /// <summary>通道：資料庫 NOTIFY 的通道名稱</summary>
    public string channel { get; set; } = string.Empty;
}

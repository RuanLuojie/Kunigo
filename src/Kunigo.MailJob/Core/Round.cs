namespace Kunigo.MailJob.Core;

/// <summary>一塊做完一輪的結果：入口照它記錄、決定下一次什麼時候醒</summary>
public class Round
{
    /// <summary>這一站有沒有設定那一塊要的外面服務（connection.connection 有那一列而且啟用）；沒有就這一輪什麼都沒做</summary>
    public bool configured { get; set; } = true;

    /// <summary>沒設定的是哪幾個服務（例：cloudflare、nas），記錄用</summary>
    public string missing { get; set; } = string.Empty;

    /// <summary>想在這個時刻再醒一次（例：黑名單下一筆到期、明天 03:00）；空的就照平常每 60 秒</summary>
    public DateTime? wake_at { get; set; }
}

namespace Kunigo.Job;

/// <summary>一輪的結果：讓入口記錄、決定下一次什麼時候醒</summary>
public class Round
{
    /// <summary>設定好了：這一站有沒有設定那一塊要的外面服務</summary>
    public bool configured { get; set; } = true;

    /// <summary>沒設定的服務：記錄裡寫是哪幾個（例：cloudflare）</summary>
    public string missing { get; set; } = string.Empty;

    /// <summary>下次醒的時刻：例：黑名單下一筆到期；空的就照平常的間隔</summary>
    public DateTime? wake_at { get; set; }
}

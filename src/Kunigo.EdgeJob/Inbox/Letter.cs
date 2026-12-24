namespace Kunigo.EdgeJob.Inbox;

/// <summary>收到的一封信：交給 mail.receive 收下的內容</summary>
public class Letter
{
    /// <summary>編號：照存在 Cloudflare 的鍵算，同一封信每次都一樣</summary>
    public Guid letter_id { get; set; }

    /// <summary>收信的人：帳號編號</summary>
    public int owner_id { get; set; }

    /// <summary>收到的時刻：Cloudflare 收到這封信的時刻</summary>
    public DateTime received_at { get; set; }

    /// <summary>寄件人：「名稱 &lt;信箱&gt;」或只有信箱</summary>
    public string sender { get; set; } = string.Empty;

    /// <summary>收件人：一個一個「名稱 &lt;信箱&gt;」或只有信箱</summary>
    public string[] recipients { get; set; } = [];

    /// <summary>副本：寫法跟收件人一樣，信上沒寫是空的</summary>
    public string[]? cc { get; set; }

    /// <summary>回覆信箱：只有信箱，信上沒寫是空的</summary>
    public string[]? reply_to { get; set; }

    /// <summary>主旨：信的主旨</summary>
    public string subject { get; set; } = string.Empty;

    /// <summary>純文字內文：信只有 html 版的是空字串</summary>
    public string body { get; set; } = string.Empty;

    /// <summary>html 內文：信裡的圖換成 data: 網址，只有純文字版的是空的</summary>
    public string? html { get; set; }

    /// <summary>附件：JSON 陣列，一個 {filename, content（base64）, content_type}</summary>
    public string files { get; set; } = "[]";

    /// <summary>標頭：JSON 物件，小寫的名稱對到它的每一個內容，照信上的順序</summary>
    public string headers { get; set; } = "{}";
}

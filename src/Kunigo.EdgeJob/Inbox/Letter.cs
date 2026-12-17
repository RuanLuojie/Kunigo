namespace Kunigo.EdgeJob.Inbox;

/// <summary>一封收到的信，交給 mail 庫收下的樣子（mail.receive 的參數）</summary>
public class Letter
{
    /// <summary>這封信的編號：照它存在 Cloudflare 的鍵算出來，同一封信每次算都一樣</summary>
    public Guid letter_id { get; set; }

    /// <summary>收信的人：帳號編號</summary>
    public int owner_id { get; set; }

    /// <summary>Cloudflare 收到這封信的時刻</summary>
    public DateTime received_at { get; set; }

    /// <summary>寄件人，「名稱 &lt;信箱&gt;」或只有信箱</summary>
    public string sender { get; set; } = string.Empty;

    /// <summary>收件人，一個一個「名稱 &lt;信箱&gt;」或只有信箱</summary>
    public string[] recipients { get; set; } = [];

    /// <summary>副本，寫法跟收件人一樣；信上沒寫是空的</summary>
    public string[]? cc { get; set; }

    /// <summary>回覆信箱（只有信箱）；信上沒寫是空的</summary>
    public string[]? reply_to { get; set; }

    /// <summary>主旨</summary>
    public string subject { get; set; } = string.Empty;

    /// <summary>內文的純文字版；信只有 html 版的是空字串（mail 庫照 html 算）</summary>
    public string body { get; set; } = string.Empty;

    /// <summary>內文的 html 版，信裡的圖換成 data: 網址；信只有純文字版的是空的</summary>
    public string? html { get; set; }

    /// <summary>附件，JSON 陣列，一個一個 {"filename", "content"（base64）, "content_type"}</summary>
    public string files { get; set; } = "[]";
}

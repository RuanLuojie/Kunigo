using System.Text.Json.Nodes;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare 回的一個回覆</summary>
public class Reply
{
    /// <summary>HTTP 狀態碼；連不上、逾時（沒拿到回覆）是空的</summary>
    public int? status_code { get; set; }

    /// <summary>回的內容，JSON 文字，原樣寫回資料庫用；不是 JSON 的包成一個 JSON 字串；沒拿到回覆是空的</summary>
    public string? body { get; set; }

    /// <summary>回的內容解開的樣子；不是 JSON 或沒拿到回覆是空的</summary>
    public JsonNode? json { get; set; }

    /// <summary>回的內容原樣的位元組：只有拿一封存著的信時才有</summary>
    public byte[]? content { get; set; }

    /// <summary>連不上、逾時時的錯誤訊息，記錄用</summary>
    public string? error { get; set; }

    /// <summary>對方回的 success 是 true（Cloudflare 的回覆都帶這一欄）</summary>
    public bool success => json is JsonObject one && one["success"] is JsonValue value && value.TryGetValue<bool>(out var ok) && ok;
}

using System.Text.Json.Nodes;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare 的回覆：給呼叫的一方看對方回了什麼</summary>
public class Reply
{
    /// <summary>狀態碼：HTTP 狀態碼；連不上、逾時是空的</summary>
    public int? status_code { get; set; }

    /// <summary>內容：回的內容的 JSON 文字，寫回資料庫用</summary>
    public string? body { get; set; }

    /// <summary>解開的內容：回的內容解成 JSON，讀欄位用</summary>
    public JsonNode? json { get; set; }

    /// <summary>原樣的內容：拿一封存著的信時回的位元組</summary>
    public byte[]? content { get; set; }

    /// <summary>錯誤訊息：連不上、逾時時記錄用</summary>
    public string? error { get; set; }

    /// <summary>成功：Cloudflare 回的 success 是 true</summary>
    public bool success => json is JsonObject one && one["success"] is JsonValue value && value.TryGetValue<bool>(out var ok) && ok;
}

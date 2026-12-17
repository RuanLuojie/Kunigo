using System.Text.Encodings.Web;
using System.Text.Json;

namespace Kunigo.MailJob.Core;

/// <summary>送給外面服務的 JSON 怎麼寫：中文、符號照原字寫出，不轉成 \uXXXX（跟原本 n8n 的 JSON.stringify 一樣）</summary>
public static class Json
{
    /// <summary>寫 JSON 的選項</summary>
    public static readonly JsonSerializerOptions Options = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
}

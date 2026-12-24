using System.Text.Encodings.Web;
using System.Text.Json;

namespace Kunigo.Job;

/// <summary>JSON 寫法：讓送給外面服務的 JSON 中文、符號照原字寫出</summary>
public static class Json
{
    /// <summary>選項：寫 JSON 時用</summary>
    public static readonly JsonSerializerOptions Options = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
}

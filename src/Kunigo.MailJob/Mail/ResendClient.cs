using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Kunigo.Job;

namespace Kunigo.MailJob.Mail;

/// <summary>Resend API：讓寄信對 Resend 送寄一封信、換新權杖的請求</summary>
public class ResendClient(HttpClient http)
{
    /// <summary>送出：把一封信的 JSON 交給 Resend</summary>
    public Task<ResendReply> SendAsync(string url, string? secret, string idempotencyKey, JsonNode body, CancellationToken cancellationToken)
    {
        var request = new HttpRequestMessage(HttpMethod.Post, url);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", secret);
        request.Headers.Add("Idempotency-Key", idempotencyKey);
        request.Content = new StringContent(body.ToJsonString(Json.Options), Encoding.UTF8, "application/json");

        return AskAsync(request, cancellationToken);
    }

    /// <summary>換新：拿換新用的那一把跟 Resend 換一組新的權杖</summary>
    public Task<ResendReply> RenewAsync(string url, string clientId, string refresh, CancellationToken cancellationToken) =>
        AskAsync(new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["grant_type"] = "refresh_token",
                ["client_id"] = clientId,
                ["refresh_token"] = refresh,
            }),
        }, cancellationToken);

    /// <summary>問 Resend：送出一個請求，交回狀態碼和內容的 JSON 文字</summary>
    private async Task<ResendReply> AskAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        using var held = request;
        using var response = await http.SendAsync(request, cancellationToken);
        var text = await response.Content.ReadAsStringAsync(cancellationToken);

        string json;
        try
        {
            json = string.IsNullOrWhiteSpace(text) ? "null" : JsonNode.Parse(text)?.ToJsonString() ?? "null";
        }
        catch (JsonException)
        {
            json = JsonValue.Create(text).ToJsonString();
        }

        return new ResendReply { status_code = (int)response.StatusCode, response = json };
    }
}

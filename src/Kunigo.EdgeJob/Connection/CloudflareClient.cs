using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Models.Shared;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare API：讓防火牆、公司信箱轉寄、收信對 Cloudflare 送請求、拿回覆</summary>
public class CloudflareClient(HttpClient http, ConnectionStore connections, Turn turn)
{
    /// <summary>送出 JSON：對 Cloudflare 送一個帶 JSON 內容的請求</summary>
    public async Task<Reply> SendAsync(HttpMethod method, string path, JsonNode? body, CancellationToken cancellationToken)
    {
        using var content = body is null ? null : new StringContent(body.ToJsonString(Json.Options), Encoding.UTF8, "application/json");

        return await SendAsync(method, path, content, false, cancellationToken);
    }

    /// <summary>送出表單：對 Cloudflare 送一個組好內容的請求（例：放收信程式）</summary>
    public Task<Reply> SendFormAsync(HttpMethod method, string path, HttpContent content, CancellationToken cancellationToken) =>
        SendAsync(method, path, content, false, cancellationToken);

    /// <summary>讀檔：從 Cloudflare 拿回一個鍵存的原樣內容（例：一封存著的信）</summary>
    public Task<Reply> ReadAsync(string path, CancellationToken cancellationToken) =>
        SendAsync(HttpMethod.Get, path, null, true, cancellationToken);

    /// <summary>換新權杖：拿換新用的那一把跟 Cloudflare 換一把新的</summary>
    public async Task<Reply> RenewAsync(vw_connection connection, CancellationToken cancellationToken)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, connection.auth_url!.TrimEnd('/') + "/token");
        request.Content = new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["grant_type"] = "refresh_token",
            ["refresh_token"] = connection.refresh!,
            ["client_id"] = connection.grant_client_id!,
        });

        return await AskAsync(request, false, cancellationToken);
    }

    /// <summary>送出：帶現在的權杖對 Cloudflare 送一個請求，拿回原樣的回覆</summary>
    private async Task<Reply> SendAsync(HttpMethod method, string path, HttpContent? content, bool bytes, CancellationToken cancellationToken)
    {
        using var seat = await turn.ShareAsync(cancellationToken);
        if (connections.QueryConnectionItem("cloudflare") is not { reachable: true } connection)
        {
            return new Reply { error = "Cloudflare 的權杖現在不能用" };
        }

        using var request = new HttpRequestMessage(method, connection.url!.TrimEnd('/') + path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", connection.secret);
        request.Content = content;

        return await AskAsync(request, bytes, cancellationToken);
    }

    /// <summary>問 Cloudflare：送出一個組好的請求，最多等 30 秒</summary>
    private async Task<Reply> AskAsync(HttpRequestMessage request, bool bytes, CancellationToken cancellationToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(30));

        try
        {
            using var response = await http.SendAsync(request, timeout.Token);
            if (bytes && response.IsSuccessStatusCode)
            {
                return new Reply { status_code = (int)response.StatusCode, content = await response.Content.ReadAsByteArrayAsync(timeout.Token) };
            }

            var text = await response.Content.ReadAsStringAsync(timeout.Token);
            JsonNode? json;
            try
            {
                json = string.IsNullOrWhiteSpace(text) ? null : JsonNode.Parse(text);
            }
            catch (JsonException)
            {
                json = null;
            }

            return new Reply
            {
                status_code = (int)response.StatusCode,
                json = json,
                body = json?.ToJsonString() ?? (string.IsNullOrEmpty(text) ? "null" : JsonValue.Create(text).ToJsonString()),
            };
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException && !cancellationToken.IsCancellationRequested)
        {
            return new Reply { error = error.Message };
        }
    }
}

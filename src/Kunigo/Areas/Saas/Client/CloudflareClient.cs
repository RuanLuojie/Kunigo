using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Kunigo.Areas.Saas.Client;

/// <summary>Cloudflare API：監控台設定和註冊用信箱帶權杖向 Cloudflare 讀資料</summary>
public class CloudflareClient(HttpClient client)
{
    /// <summary>讀一個路徑：讀得到交回內容，連不上、逾時、權杖不對、不是 JSON 是空的</summary>
    public async Task<JsonNode?> Get(string api, string token, string path, CancellationToken cancellationToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(15));

        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, string.Concat(api.TrimEnd('/'), path));
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            using var response = await client.SendAsync(request, timeout.Token);
            var text = await response.Content.ReadAsStringAsync(timeout.Token);

            return response.IsSuccessStatusCode ? JsonNode.Parse(text) : null;
        }
        catch (Exception error) when (error is HttpRequestException or JsonException or InvalidOperationException or FormatException
                                      || error is OperationCanceledException && !cancellationToken.IsCancellationRequested)
        {
            return null;
        }
    }
}

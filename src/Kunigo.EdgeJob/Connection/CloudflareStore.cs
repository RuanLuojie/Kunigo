using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Models.Edge;
using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare API：黑名單同步、公司信箱轉寄（Email Routing）、公司信箱收信（Workers、Workers KV）</summary>
/// <remarks>網址取 connection 那一列的 url，空的用設定 Cloudflare:ApiUrl；權杖是那一列解開的 secret。每個呼叫最多等 Cloudflare:TimeoutSeconds 秒。
/// 一律回 Reply：對方回什麼（含 4xx、5xx）原樣交回；連不上、逾時 status_code 是空的，由呼叫的一方決定要不要寫結果。</remarks>
public class CloudflareStore(HttpClient http, CloudflareStore.CloudflareSettings settings)
{
    #region 黑名單同步

    /// <summary>整份換掉 IP 清單的項目</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="listId">IP 清單編號</param>
    /// <param name="items">全部項目，一項 {ip, comment}</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> ReplaceListItemsAsync(vw_connection connection, string accountId, string listId, JsonNode items, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Put, $"/accounts/{accountId}/rules/lists/{listId}/items", items, cancellationToken);

    /// <summary>帳號底下的網域，一頁 50 個</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="page">第幾頁，從 1 開始</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryZoneItemsAsync(vw_connection connection, string accountId, int page, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/zones?account.id={Uri.EscapeDataString(accountId)}&per_page=50&page={page}", null, cancellationToken);

    /// <summary>一個網域的自訂規則（http_request_firewall_custom 這一階段的入口規則組）</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="zoneId">zone 編號</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryRulesetItemAsync(vw_connection connection, string zoneId, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/zones/{zoneId}/rulesets/phases/http_request_firewall_custom/entrypoint", null, cancellationToken);

    /// <summary>改一條規則</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="zoneId">zone 編號</param>
    /// <param name="rulesetId">規則組編號</param>
    /// <param name="ruleId">規則編號</param>
    /// <param name="rule">新的規則內容</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> UpdateRuleAsync(vw_connection connection, string zoneId, string rulesetId, string ruleId, JsonNode rule, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Patch, $"/zones/{zoneId}/rulesets/{rulesetId}/rules/{ruleId}", rule, cancellationToken);

    /// <summary>在一個網域的自訂規則組最後面加一條規則</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="zoneId">zone 編號</param>
    /// <param name="rulesetId">規則組編號</param>
    /// <param name="rule">規則內容（ref、說明、動作、條件、開或關）</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> InsertRuleAsync(vw_connection connection, string zoneId, string rulesetId, JsonNode rule, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Post, $"/zones/{zoneId}/rulesets/{rulesetId}/rules", rule, cancellationToken);

    /// <summary>網域還沒有自訂規則時，建它的自訂規則組（http_request_firewall_custom 這一階段的入口規則組），連同裡面的規則</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="zoneId">zone 編號</param>
    /// <param name="rules">規則組裡的規則</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> InsertRulesetAsync(vw_connection connection, string zoneId, JsonArray rules, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Put, $"/zones/{zoneId}/rulesets/phases/http_request_firewall_custom/entrypoint", new JsonObject { ["rules"] = rules }, cancellationToken);

    #endregion

    #region 公司信箱轉寄

    /// <summary>用網域查 zone（一併帶回它屬於哪一個帳號）；只找名字完全一樣的 zone，子網域要由呼叫的一方往上一層再查</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="domain">網域</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryZoneItemAsync(vw_connection connection, string domain, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/zones?name={Uri.EscapeDataString(domain)}", null, cancellationToken);

    /// <summary>送一個收信位址：方法、路徑、內容都照 vw_address 算好的</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="method">HTTP 方法</param>
    /// <param name="path">接在 API 網址後面的路徑（{zone}、{account} 已換好）</param>
    /// <param name="payload">內容</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> SendAddressAsync(vw_connection connection, string method, string path, JsonNode? payload, CancellationToken cancellationToken) =>
        SendAsync(connection, new HttpMethod(method), path, payload, cancellationToken);

    #endregion

    #region 公司信箱收信

    /// <summary>帳號底下的 Workers KV，一頁 100 個</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryNamespaceItemsAsync(vw_connection connection, string accountId, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/accounts/{accountId}/storage/kv/namespaces?per_page=100", (JsonNode?)null, cancellationToken);

    /// <summary>建一個 Workers KV</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="title">名字</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> InsertNamespaceAsync(vw_connection connection, string accountId, string title, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Post, $"/accounts/{accountId}/storage/kv/namespaces", new JsonObject { ["title"] = title }, cancellationToken);

    /// <summary>放上收信程式：設定（主檔、相容日期、綁上的 Workers KV）和原始碼一起送</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="path">接在 API 網址後面的路徑（{account} 已換好）</param>
    /// <param name="metadata">設定；main_module 是原始碼那一份的檔名</param>
    /// <param name="script">原始碼</param>
    /// <param name="cancellationToken">程式結束</param>
    public async Task<Reply> SendScriptAsync(vw_connection connection, string path, JsonNode metadata, string script, CancellationToken cancellationToken)
    {
        var module = metadata["main_module"]!.GetValue<string>();
        var file = new StringContent(script, Encoding.UTF8);
        file.Headers.ContentType = new MediaTypeHeaderValue("application/javascript+module");

        using var content = new MultipartFormDataContent
        {
            { new StringContent(metadata.ToJsonString(Json.Options), Encoding.UTF8, "application/json"), "metadata" },
            { file, module, module },
        };

        return await SendAsync(connection, HttpMethod.Put, path, content, false, cancellationToken);
    }

    /// <summary>一個 Workers KV 裡開頭是某一段字的鍵，最多 1000 個；每個鍵帶著存的時候附的資料（metadata）</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="namespaceId">Workers KV 的識別碼</param>
    /// <param name="prefix">鍵開頭的那一段字</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryKeyItemsAsync(vw_connection connection, string accountId, string namespaceId, string prefix, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/accounts/{accountId}/storage/kv/namespaces/{namespaceId}/keys?limit=1000&prefix={Uri.EscapeDataString(prefix)}", (JsonNode?)null, cancellationToken);

    /// <summary>一個鍵存的內容，原樣的位元組放在 content；鍵不在回 404</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="namespaceId">Workers KV 的識別碼</param>
    /// <param name="key">鍵</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> QueryValueItemAsync(vw_connection connection, string accountId, string namespaceId, string key, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Get, $"/accounts/{accountId}/storage/kv/namespaces/{namespaceId}/values/{Uri.EscapeDataString(key)}", null, true, cancellationToken);

    /// <summary>刪掉一個鍵</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="accountId">帳號編號</param>
    /// <param name="namespaceId">Workers KV 的識別碼</param>
    /// <param name="key">鍵</param>
    /// <param name="cancellationToken">程式結束</param>
    public Task<Reply> DeleteValueAsync(vw_connection connection, string accountId, string namespaceId, string key, CancellationToken cancellationToken) =>
        SendAsync(connection, HttpMethod.Delete, $"/accounts/{accountId}/storage/kv/namespaces/{namespaceId}/values/{Uri.EscapeDataString(key)}", (JsonNode?)null, cancellationToken);

    #endregion

    #region 送出

    /// <summary>送一個帶 JSON 內容的請求，回覆原樣交回；連不上、逾時 status_code 是空的</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="method">HTTP 方法</param>
    /// <param name="path">接在 API 網址後面的路徑</param>
    /// <param name="body">JSON 內容；沒有是空的</param>
    /// <param name="cancellationToken">程式結束</param>
    private async Task<Reply> SendAsync(vw_connection connection, HttpMethod method, string path, JsonNode? body, CancellationToken cancellationToken)
    {
        using var content = body is null ? null : new StringContent(body.ToJsonString(Json.Options), Encoding.UTF8, "application/json");

        return await SendAsync(connection, method, path, content, false, cancellationToken);
    }

    /// <summary>送一個請求，回覆原樣交回；連不上、逾時 status_code 是空的</summary>
    /// <param name="connection">Cloudflare 的連線資訊</param>
    /// <param name="method">HTTP 方法</param>
    /// <param name="path">接在 API 網址後面的路徑</param>
    /// <param name="content">送出的內容；沒有是空的</param>
    /// <param name="bytes">回成功時，回的內容是不是原樣的位元組（放在 content），不是 JSON</param>
    /// <param name="cancellationToken">程式結束</param>
    private async Task<Reply> SendAsync(vw_connection connection, HttpMethod method, string path, HttpContent? content, bool bytes, CancellationToken cancellationToken)
    {
        var root = (string.IsNullOrWhiteSpace(connection.url) ? settings.ApiUrl : connection.url).TrimEnd('/');
        using var request = new HttpRequestMessage(method, root + path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", connection.secret);
        request.Content = content;

        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(settings.TimeoutSeconds));

        try
        {
            using var response = await http.SendAsync(request, timeout.Token);
            if (bytes && response.IsSuccessStatusCode)
            {
                return new Reply { status_code = (int)response.StatusCode, content = await response.Content.ReadAsByteArrayAsync(timeout.Token) };
            }

            var text = await response.Content.ReadAsStringAsync(timeout.Token);
            var json = Parse(text);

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

    /// <summary>回的內容解成 JSON；不是 JSON 回空的</summary>
    /// <param name="text">回的內容</param>
    private static JsonNode? Parse(string text)
    {
        try
        {
            return string.IsNullOrWhiteSpace(text) ? null : JsonNode.Parse(text);
        }
        catch (JsonException)
        {
            return null;
        }
    }

    #endregion

    #region 模型

    /// <summary>Cloudflare 設定（Cloudflare，啟動時讀一次）</summary>
    public class CloudflareSettings
    {
        /// <summary>connection 那一列的 url 空的時用的 API 網址</summary>
        public string ApiUrl { get; set; } = "https://api.cloudflare.com/client/v4";

        /// <summary>每個呼叫最多等幾秒</summary>
        public int TimeoutSeconds { get; set; } = 30;
    }

    #endregion
}

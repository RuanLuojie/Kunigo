using System.Text.Json;
using System.Text.Json.Nodes;

namespace Kunigo.Areas.Saas.Client;

/// <summary>連接 API：監控台設定連接外部服務時，跟對方登記這個站台、拿授權碼換權杖、收回權杖</summary>
public class ConnectClient(HttpClient client)
{
    /// <summary>回來的位址：管理員在對方的頁面同意後，回到站台的這個路徑，後面接是哪一個服務（例：/connect/resend）</summary>
    public const string Back = "/connect";

    /// <summary>登記：跟對方登記這個站台、回來的位址、要的權限，拿到用戶端代號</summary>
    public Task<Reply> Register(string url, string site, string redirect, string scope, CancellationToken cancellationToken) =>
        Send(url, JsonContent.Create(new
        {
            client_name = "Kunigo",
            client_uri = site,
            redirect_uris = new[] { redirect },
            grant_types = new[] { "authorization_code", "refresh_token" },
            token_endpoint_auth_method = "none",
            scope,
        }), cancellationToken);

    /// <summary>換權杖：拿管理員同意後的授權碼跟對方換權杖和換新用的那一把</summary>
    public Task<Reply> Exchange(string url, string clientId, string code, string redirect, string verifier, CancellationToken cancellationToken) =>
        Send(url, new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["grant_type"] = "authorization_code",
            ["client_id"] = clientId,
            ["code"] = code,
            ["redirect_uri"] = redirect,
            ["code_verifier"] = verifier,
        }), cancellationToken);

    /// <summary>收回權杖：不用的那一把請對方作廢</summary>
    public Task<Reply> Revoke(string url, string clientId, string token, CancellationToken cancellationToken) =>
        Send(url, new FormUrlEncodedContent(new Dictionary<string, string> { ["client_id"] = clientId, ["token"] = token }), cancellationToken);

    /// <summary>送出：對方回的狀態碼和內容；連不上、逾時狀態碼是 0，回的不是 JSON 內容是空的</summary>
    private async Task<Reply> Send(string url, HttpContent content, CancellationToken cancellationToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(TimeSpan.FromSeconds(15));

        try
        {
            using (content)
            {
                using var response = await client.PostAsync(url, content, timeout.Token);
                var text = await response.Content.ReadAsStringAsync(timeout.Token);

                try
                {
                    return new Reply { status = (int)response.StatusCode, body = JsonNode.Parse(text) as JsonObject };
                }
                catch (JsonException)
                {
                    return new Reply { status = (int)response.StatusCode };
                }
            }
        }
        catch (Exception error) when (error is HttpRequestException || error is OperationCanceledException && !cancellationToken.IsCancellationRequested)
        {
            return new Reply();
        }
    }

    /// <summary>對方的回覆：狀態碼和內容</summary>
    public class Reply
    {
        /// <summary>狀態碼：對方回的 HTTP 狀態碼；連不上是 0</summary>
        public int status { get; set; }

        /// <summary>內容：回的 JSON；不是 JSON 是空的</summary>
        public JsonObject? body { get; set; }

        /// <summary>原因：對方寫的錯誤說明，沒寫說明就是錯誤代號</summary>
        public string reason => string.Concat(body?["error_description"] ?? body?["message"] ?? body?["error"]);
    }
}

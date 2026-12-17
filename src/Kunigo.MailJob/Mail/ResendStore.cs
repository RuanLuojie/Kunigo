using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Models.Mail;
using Kunigo.MailJob.Core;

namespace Kunigo.MailJob.Mail;

/// <summary>用 Resend 的 API 寄一封信</summary>
/// <remarks>
/// POST Mail:ResendUrl，帶信的編號當 Idempotency-Key；一律送換好變數的 html，不用 Resend 的範本。內文的圖當附件送，content_id 是 vw_mail 給的 cid。
/// 結果照寄信的規則分：2xx＝sent；4xx、5xx＝rejected；連不上（解析不到主機、連線被拒、TLS 失敗）＝rejected；
/// 送出之後等不到回覆、回覆斷掉＝不知道（outcome 空的，不寫 result）。最多等 Mail:SendSeconds 秒；程式結束時不中斷正在寄的這一封。
/// </remarks>
public class ResendStore(HttpClient http, MailLogic.MailSettings settings)
{
    #region 寄信

    /// <summary>用一個 Resend 寄件服務寄一封信</summary>
    /// <param name="sender">寄件服務（secret 是 API 金鑰）</param>
    /// <param name="letter">信（vw_mail 的一列）</param>
    public async Task<SendResult> SendAsync(vw_sender sender, vw_mail letter)
    {
        // 照信的內容組成 Resend 要的 JSON
        var body = new JsonObject
        {
            ["from"] = letter.from,
            ["to"] = new JsonArray([.. (letter.recipients ?? []).Select(one => JsonValue.Create(one))]),
            ["subject"] = letter.subject ?? string.Empty,
            ["html"] = letter.html ?? string.Empty,
        };

        if (letter.cc is { Count: > 0 })
        {
            body["cc"] = new JsonArray([.. letter.cc.Select(one => JsonValue.Create(one))]);
        }

        if (letter.bcc is { Count: > 0 })
        {
            body["bcc"] = new JsonArray([.. letter.bcc.Select(one => JsonValue.Create(one))]);
        }

        if (letter.reply_to is { Count: > 0 })
        {
            body["reply_to"] = new JsonArray([.. letter.reply_to.Select(one => JsonValue.Create(one))]);
        }

        if (letter.headers is not null)
        {
            body["headers"] = JsonNode.Parse(letter.headers);
        }

        // 附件照信寫的送；內文的圖也當附件送，content_id 對到內文的 cid:<名字>
        var attachments = JsonNode.Parse(letter.attachments ?? "[]") as JsonArray ?? [];
        foreach (var image in (JsonNode.Parse(letter.images ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
        {
            var cid = image["cid"]!.GetValue<string>();
            var type = image["content_type"]?.GetValue<string>() ?? "application/octet-stream";
            attachments.Add(new JsonObject
            {
                ["filename"] = $"{cid}.{type.Split('/').Last().Split('+').First()}",
                ["content"] = image["content"]!.GetValue<string>(),
                ["content_type"] = type,
                ["content_id"] = cid,
            });
        }

        if (attachments.Count > 0)
        {
            body["attachments"] = attachments;
        }

        using var request = new HttpRequestMessage(HttpMethod.Post, settings.ResendUrl);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", sender.secret);
        request.Headers.Add("Idempotency-Key", letter.id.ToString());
        request.Content = new StringContent(body.ToJsonString(Json.Options), Encoding.UTF8, "application/json");

        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(settings.SendSeconds));

        try
        {
            using var response = await http.SendAsync(request, timeout.Token);
            var text = await response.Content.ReadAsStringAsync(timeout.Token);
            var status = (int)response.StatusCode;

            return new SendResult
            {
                outcome = status is >= 200 and < 300 ? "sent" : "rejected",
                status_code = status,
                response = Text(text),
            };
        }
        catch (HttpRequestException error) when (error.HttpRequestError is HttpRequestError.NameResolutionError or HttpRequestError.ConnectionError or HttpRequestError.SecureConnectionError or HttpRequestError.ProxyTunnelError)
        {
            // 信還沒交出去：連不上 Resend
            return new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = error.Message, ["kind"] = error.HttpRequestError.ToString() }.ToJsonString() };
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException)
        {
            // 送出之後等不到回覆或回覆斷掉：不知道 Resend 收下沒有
            return new SendResult { outcome = null, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
        }
    }

    /// <summary>回的內容原樣變成 JSON 文字；不是 JSON 的包成一個 JSON 字串</summary>
    /// <param name="text">回的內容</param>
    private static string Text(string text)
    {
        try
        {
            return string.IsNullOrWhiteSpace(text) ? "null" : JsonNode.Parse(text)?.ToJsonString() ?? "null";
        }
        catch (JsonException)
        {
            return JsonValue.Create(text).ToJsonString();
        }
    }

    #endregion
}

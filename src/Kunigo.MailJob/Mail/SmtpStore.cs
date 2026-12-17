using System.Text.Json.Nodes;
using MailKit;
using MailKit.Net.Smtp;
using MailKit.Security;
using MimeKit;
using Models.Mail;

namespace Kunigo.MailJob.Mail;

/// <summary>用 SMTP 寄一封信（MailKit）</summary>
/// <remarks>
/// 465 埠連上就走 SSL，其他埠對方有提供就走 STARTTLS；寄件服務有填帳號才登入。內文的圖夾在信裡，Content-Id 是 vw_mail 給的 cid。
/// 結果照寄信的規則分：對方收下（DATA 之後回 250）＝sent；連不上、登入失敗、對方回 4xx／5xx＝rejected；
/// 信已經開始交出去之後斷線或等不到最後的回覆＝不知道（outcome 空的，不寫 result）。最多等 Mail:SendSeconds 秒，比 start 的時限短。
/// 程式結束時不中斷正在寄的這一封，寄完才停。
/// </remarks>
public class SmtpStore(HttpClient http, MailLogic.MailSettings settings)
{
    #region 寄信

    /// <summary>用一個 SMTP 寄件服務寄一封信</summary>
    /// <param name="sender">寄件服務</param>
    /// <param name="letter">信（vw_mail 的一列）</param>
    public async Task<SendResult> SendAsync(vw_sender sender, vw_mail letter)
    {
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(settings.SendSeconds));
        var handover = new Handover();

        try
        {
            // 照信的內容組成 MIME：收件人、主旨、內文、內文的圖、附件、自訂標頭
            var message = await BuildAsync(letter, timeout.Token);

            using var client = new SmtpClient();
            await client.ConnectAsync(sender.host ?? throw new InvalidOperationException("SMTP 寄件服務沒有填主機"), sender.port ?? 587, sender.port == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTlsWhenAvailable, timeout.Token);

            if (!string.IsNullOrEmpty(sender.username))
            {
                await client.AuthenticateAsync(sender.username, sender.secret ?? string.Empty, timeout.Token);
            }

            var reply = await client.SendAsync(message, timeout.Token, handover);

            try
            {
                await client.DisconnectAsync(true, CancellationToken.None);
            }
            catch (Exception)
            {
                // 信已經收下了，斷線時的錯不影響結果
            }

            // 收下了；有幾個收件人被拒時一併記下（其他收件人照樣寄出）
            return new SendResult
            {
                outcome = "sent",
                status_code = 250,
                response = new JsonObject
                {
                    ["reply"] = reply.ResponseText,
                    ["rejected_recipients"] = new JsonArray([.. reply.RejectedRecipients.Select(one => JsonValue.Create(one.Address))]),
                }.ToJsonString(),
            };
        }
        catch (SmtpCommandException error)
        {
            // 對方明白回了 4xx／5xx（寄件人、收件人、DATA 或信的內容被拒）
            return new SendResult { outcome = "rejected", status_code = (int)error.StatusCode, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.ErrorCode.ToString() }.ToJsonString() };
        }
        catch (AuthenticationException error)
        {
            // 帳號、密碼錯
            return new SendResult { outcome = "rejected", status_code = 535, response = new JsonObject { ["error"] = error.Message, ["kind"] = "Authentication" }.ToJsonString() };
        }
        catch (Exception error) when (!handover.Started)
        {
            // 信還沒開始交出去：連不上、TLS 失敗、逾時、信的內容組不起來（例：寄件人不是信箱）
            return new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
        }
        catch (Exception error)
        {
            // 信已經開始交出去才斷線或逾時：不知道對方收下沒有
            return new SendResult { outcome = null, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
        }
    }

    /// <summary>照 vw_mail 的一列組成 MIME 信</summary>
    /// <param name="letter">信</param>
    /// <param name="cancellationToken">逾時</param>
    private async Task<MimeMessage> BuildAsync(vw_mail letter, CancellationToken cancellationToken)
    {
        var from = MailboxAddress.Parse(letter.from ?? throw new InvalidOperationException("這封信沒有寄件人，範本也沒有"));
        var message = new MimeMessage();
        message.From.Add(from);
        message.To.AddRange((letter.recipients ?? []).Select(InternetAddress.Parse));
        message.Cc.AddRange((letter.cc ?? []).Select(InternetAddress.Parse));
        message.Bcc.AddRange((letter.bcc ?? []).Select(InternetAddress.Parse));
        message.ReplyTo.AddRange((letter.reply_to ?? []).Select(InternetAddress.Parse));
        message.Subject = letter.subject ?? string.Empty;

        // 信的編號放進 Message-Id，收件端看得到是哪一封
        message.MessageId = $"{letter.id}@{from.Domain}";

        foreach (var header in JsonNode.Parse(letter.headers ?? "{}") as JsonObject ?? [])
        {
            message.Headers.Add(header.Key, header.Value?.ToString() ?? string.Empty);
        }

        var body = new BodyBuilder { HtmlBody = letter.html ?? string.Empty };

        // 內文的圖：Content-Id 照 cid，內文寫 cid:<名字> 就對得到
        foreach (var image in (JsonNode.Parse(letter.images ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
        {
            var cid = image["cid"]!.GetValue<string>();
            var part = body.LinkedResources.Add(cid, Convert.FromBase64String(image["content"]!.GetValue<string>()), ContentType.Parse(image["content_type"]?.GetValue<string>() ?? "application/octet-stream"));
            part.ContentId = cid;
        }

        // 附件：形狀照 Resend（content 是 base64，或 path 是網址）
        foreach (var attachment in (JsonNode.Parse(letter.attachments ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
        {
            var content = attachment["content"]?.GetValue<string>() is { } base64
                ? Convert.FromBase64String(base64)
                : await http.GetByteArrayAsync(attachment["path"]!.GetValue<string>(), cancellationToken);
            var name = attachment["filename"]?.GetValue<string>() ?? "attachment";
            var part = attachment["content_type"]?.GetValue<string>() is { } type
                ? body.Attachments.Add(name, content, ContentType.Parse(type))
                : body.Attachments.Add(name, content);

            if (attachment["content_id"]?.GetValue<string>() is { } contentId)
            {
                part.ContentId = contentId;
            }
        }

        message.Body = body.ToMessageBody();

        return message;
    }

    #endregion

    #region 模型

    /// <summary>信開始交出去了沒有：MailKit 開始送信的內容時回報進度</summary>
    private sealed class Handover : ITransferProgress
    {
        /// <summary>信的內容已經開始送出</summary>
        public bool Started { get; private set; }

        /// <summary>送出了一段（知道總長）</summary>
        /// <param name="bytesTransferred">已送出的位元組</param>
        /// <param name="totalSize">總長</param>
        public void Report(long bytesTransferred, long totalSize) => Started = true;

        /// <summary>送出了一段</summary>
        /// <param name="bytesTransferred">已送出的位元組</param>
        public void Report(long bytesTransferred) => Started = true;
    }

    #endregion
}

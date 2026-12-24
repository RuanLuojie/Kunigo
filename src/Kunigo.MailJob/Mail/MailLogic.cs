using System.Text.Json.Nodes;
using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.EntityFrameworkCore;
using MimeKit;
using Models.Shared;
using Npgsql;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信：讓 Kunigo 排進來的信和人員在 WebMail 寫的信照管理員設的寄件服務寄出去，一封只寄一次</summary>
public class MailLogic(MailStore store, SmtpClient smtp, ResendClient resend, MailLogic.MailSettings settings, ILogger<MailLogic> logger)
{
    /// <summary>換新 Resend 的權杖：vw_sender 說該換新的每一份授權，先寫開始再跟 Resend 換；換到的存起來，被拒絕的記下原因，連不上的過了時限再換</summary>
    public async Task<int> RenewAsync(CancellationToken stoppingToken)
    {
        var renewed = 0;

        foreach (var one in store.QuerySenderItems().Where(row => row.refresh_due == true))
        {
            try
            {
                store.InsertSenderList([new sender { type = "start", sender_id = one.id, attempt = one.attempt, expires_at = DateTime.UtcNow.AddSeconds(settings.RenewClaimSeconds) }]);
            }
            catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
            {
                continue;
            }

            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
            timeout.CancelAfter(TimeSpan.FromSeconds(settings.RenewSeconds));
            ResendReply reply;

            try
            {
                reply = await resend.RenewAsync(settings.RenewUrl, one.client_id!, one.refresh!, timeout.Token);
            }
            catch (Exception error) when (error is HttpRequestException or OperationCanceledException)
            {
                logger.LogWarning("寄件服務 {Sender} 的 Resend 權杖換新：連不上 Resend（{Kind}），過了時限再換", one.id, error.GetType().Name);
                continue;
            }

            var body = JsonNode.Parse(reply.response) as JsonObject;
            var access = string.Concat(body?["access_token"]);
            var refresh = string.Concat(body?["refresh_token"]);
            double.TryParse(string.Concat(body?["expires_in"]), out var seconds);

            if (access != "" && refresh != "")
            {
                try
                {
                    store.InsertSenderList([
                        new sender
                        {
                            id = one.grant_id!.Value,
                            type = "grant",
                            sender_id = one.id,
                            client_id = one.client_id,
                            secret_plain = access,
                            refresh_plain = refresh,
                            linked_at = one.linked_at,
                            expires_at = DateTime.UtcNow.AddSeconds(seconds),
                        },
                        new sender { type = "result", sender_id = one.id, attempt = one.attempt, outcome = "done" },
                    ]);
                    renewed++;
                }
                catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.RaiseException })
                {
                    logger.LogInformation("寄件服務 {Sender} 的 Resend 權杖換新：換到一半管理員重新連接了，留重新連接的", one.id);
                    continue;
                }
            }
            else if (reply.status_code is 400 or 401)
            {
                store.InsertSenderList([new sender { type = "result", sender_id = one.id, attempt = one.attempt, outcome = "refused", reason = string.Concat(body?["error_description"] ?? body?["message"] ?? body?["error"]) }]);
            }

            logger.LogInformation("寄件服務 {Sender} 的 Resend 權杖換新：{Code} {Reason}", one.id, reply.status_code, access != "" ? string.Empty : string.Concat(body?["error"]));
        }

        return renewed;
    }

    /// <summary>寄出排著的信：把 vw_mail 裡排著的每一封交給寄件服務，記下寄送過程</summary>
    public async Task<int> SendQueuedAsync(CancellationToken stoppingToken)
    {
        var sent = 0;
        int taken;

        do
        {
            taken = 0;

            foreach (var letter in store.QueryMailItems())
            {
                if (stoppingToken.IsCancellationRequested)
                {
                    break;
                }

                try
                {
                    store.InsertMailList([new mail
                    {
                        type = "start",
                        mail_id = letter.id,
                        attempt = letter.attempt,
                        sender_id = letter.sender_id,
                        expires_at = DateTime.UtcNow.AddSeconds(settings.ClaimSeconds),
                    }]);
                }
                catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
                {
                    continue;
                }

                taken++;

                var sender = store.QuerySenderItem(letter.sender_id!.Value);
                SendResult result;

                if (sender?.type == "smtp")
                {
                    using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(settings.SendSeconds));
                    var handover = new Handover();

                    try
                    {
                        var from = MailboxAddress.Parse(letter.from ?? throw new InvalidOperationException("這封信沒有寄件人，範本也沒有"));
                        var message = new MimeMessage();
                        message.From.Add(from);
                        message.To.AddRange((letter.recipients ?? []).Select(InternetAddress.Parse));
                        message.Cc.AddRange((letter.cc ?? []).Select(InternetAddress.Parse));
                        message.Bcc.AddRange((letter.bcc ?? []).Select(InternetAddress.Parse));
                        message.ReplyTo.AddRange((letter.reply_to ?? []).Select(InternetAddress.Parse));
                        message.Subject = letter.subject ?? string.Empty;
                        message.MessageId = $"{letter.id}@{from.Domain}";

                        foreach (var header in JsonNode.Parse(letter.headers ?? "{}") as JsonObject ?? [])
                        {
                            message.Headers.Add(header.Key, header.Value?.ToString() ?? string.Empty);
                        }

                        var body = new BodyBuilder { HtmlBody = letter.html ?? string.Empty };

                        foreach (var image in (JsonNode.Parse(letter.images ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
                        {
                            var cid = image["cid"]!.GetValue<string>();
                            var part = body.LinkedResources.Add(cid, Convert.FromBase64String(image["content"]!.GetValue<string>()), ContentType.Parse(image["content_type"]!.GetValue<string>()));
                            part.ContentId = cid;
                        }

                        foreach (var attachment in (JsonNode.Parse(letter.attachments ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
                        {
                            var content = attachment["content"]?.GetValue<string>() is { } base64
                                ? Convert.FromBase64String(base64)
                                : await smtp.DownloadAsync(attachment["path"]!.GetValue<string>(), timeout.Token);
                            var name = attachment["filename"]!.GetValue<string>();
                            var part = attachment["content_type"]?.GetValue<string>() is { } type
                                ? body.Attachments.Add(name, content, ContentType.Parse(type))
                                : body.Attachments.Add(name, content);

                            if (attachment["content_id"]?.GetValue<string>() is { } contentId)
                            {
                                part.ContentId = contentId;
                            }
                        }

                        message.Body = body.ToMessageBody();

                        var reply = await smtp.SendAsync(
                            sender.host!,
                            sender.port!.Value,
                            sender.port == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTlsWhenAvailable,
                            sender.username,
                            sender.secret,
                            message,
                            handover,
                            timeout.Token);

                        result = new SendResult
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
                        result = new SendResult { outcome = "rejected", status_code = (int)error.StatusCode, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.ErrorCode.ToString() }.ToJsonString() };
                    }
                    catch (AuthenticationException error)
                    {
                        result = new SendResult { outcome = "rejected", status_code = 535, response = new JsonObject { ["error"] = error.Message, ["kind"] = "Authentication" }.ToJsonString() };
                    }
                    catch (Exception error) when (!handover.started)
                    {
                        result = new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
                    }
                    catch (Exception error)
                    {
                        result = new SendResult { outcome = null, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
                    }
                }
                else if (sender?.type == "resend")
                {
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

                    var attachments = JsonNode.Parse(letter.attachments ?? "[]") as JsonArray ?? [];
                    foreach (var image in (JsonNode.Parse(letter.images ?? "[]") as JsonArray ?? []).OfType<JsonObject>())
                    {
                        var cid = image["cid"]!.GetValue<string>();
                        var type = image["content_type"]!.GetValue<string>();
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

                    using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(settings.SendSeconds));

                    try
                    {
                        var reply = await resend.SendAsync(settings.ResendUrl, sender.secret, $"{letter.id}", body, timeout.Token);
                        result = new SendResult
                        {
                            outcome = reply.status_code is >= 200 and < 300 ? "sent" : "rejected",
                            status_code = reply.status_code,
                            response = reply.response,
                        };
                    }
                    catch (HttpRequestException error) when (error.HttpRequestError is HttpRequestError.NameResolutionError or HttpRequestError.ConnectionError or HttpRequestError.SecureConnectionError or HttpRequestError.ProxyTunnelError)
                    {
                        result = new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = error.Message, ["kind"] = error.HttpRequestError.ToString() }.ToJsonString() };
                    }
                    catch (Exception error) when (error is HttpRequestException or OperationCanceledException)
                    {
                        result = new SendResult { outcome = null, response = new JsonObject { ["error"] = error.Message, ["kind"] = error.GetType().Name }.ToJsonString() };
                    }
                }
                else
                {
                    result = new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = $"寄件服務 {letter.sender_id} 不存在，或種類不是 smtp、resend" }.ToJsonString() };
                }

                if (result.outcome is not null)
                {
                    store.InsertMailList([new mail
                    {
                        type = "result",
                        mail_id = letter.id,
                        attempt = letter.attempt,
                        sender_id = letter.sender_id,
                        outcome = result.outcome,
                        status_code = result.status_code,
                        response = result.response,
                    }]);
                }

                sent += result.outcome == "sent" ? 1 : 0;
                logger.LogInformation("信 {Id} 第 {Attempt} 次，寄件服務 {Sender}（{Type}）：{Outcome} {Code} {Response}",
                    letter.id, letter.attempt, letter.sender_id, sender?.type, result.outcome ?? "不知道結果", result.status_code, result.outcome == "sent" ? string.Empty : result.response);
            }
        }
        while (taken > 0 && !stoppingToken.IsCancellationRequested);

        return sent;
    }

    /// <summary>寄信設定：Resend 的網址、寄一封和換新權杖的時限</summary>
    public class MailSettings
    {
        /// <summary>Resend 網址：寄信的 API</summary>
        public string ResendUrl { get; set; } = "https://api.resend.com/emails";

        /// <summary>Resend 換新網址：換新權杖的 API</summary>
        public string RenewUrl { get; set; } = "https://api.resend.com/oauth/token";

        /// <summary>寄一封的時限：最多等幾秒，比 start 的時限短</summary>
        public int SendSeconds { get; set; } = 120;

        /// <summary>start 的時限：過了還沒有結果就算不確定</summary>
        public int ClaimSeconds { get; set; } = 180;

        /// <summary>換新的時限：跟 Resend 換新權杖最多等幾秒，比換新的 start 的時限短</summary>
        public int RenewSeconds { get; set; } = 20;

        /// <summary>換新的 start 的時限：過了還沒有結果就重做</summary>
        public int RenewClaimSeconds { get; set; } = 60;
    }
}

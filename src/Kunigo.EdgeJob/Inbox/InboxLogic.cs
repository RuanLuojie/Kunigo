using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using MimeKit;
using Kunigo.EdgeJob.Connection;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信：讓寄到公司信箱的信進收信人的 WebMail 收件匣</summary>
public class InboxLogic(InboxStore store, ConnectionStore connections, CloudflareClient cloudflare, ILogger<InboxLogic> logger)
{
    /// <summary>拿信：把存在 Cloudflare 的信收進收信人的收件匣</summary>
    public async Task<Round> ReceiveMailListAsync(CancellationToken stoppingToken)
    {
        var connection = connections.QueryConnectionItem("cloudflare");
        if (connection is not { usable: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        if (store.QueryInboxItems().Count == 0)
        {
            return new Round();
        }

        var accountId = connection.cf_account_id;

        var spaces = await cloudflare.SendAsync(HttpMethod.Get, $"/accounts/{accountId}/storage/kv/namespaces?per_page=100", null, stoppingToken);
        var spaceId = (spaces.json?["result"] as JsonArray)?.FirstOrDefault(one => one?["title"]?.GetValue<string>() == Script.Namespace)?["id"]?.GetValue<string>()
            ?? throw new InvalidOperationException($"找不到存信的 Workers KV（{Script.Namespace}）：{spaces.status_code} {spaces.body ?? spaces.error}");

        var keys = await cloudflare.SendAsync(HttpMethod.Get, $"/accounts/{accountId}/storage/kv/namespaces/{spaceId}/keys?limit=1000&prefix={Uri.EscapeDataString("mail/")}", null, stoppingToken);
        if (!keys.success)
        {
            throw new InvalidOperationException($"列存在 Cloudflare 的信沒做成：{keys.status_code} {keys.body ?? keys.error}");
        }

        foreach (var key in keys.json!["result"] as JsonArray ?? [])
        {
            if (stoppingToken.IsCancellationRequested)
            {
                break;
            }

            var name = key!["name"]!.GetValue<string>();
            var end = name.LastIndexOf('/');
            var to = end > "mail/".Length ? name["mail/".Length..end] : string.Empty;
            var owner = store.QueryInboxItem(to);

            if (owner?.account_id is not { } ownerId)
            {
                var dropped = await cloudflare.SendAsync(HttpMethod.Delete, $"/accounts/{accountId}/storage/kv/namespaces/{spaceId}/values/{Uri.EscapeDataString(name)}", null, stoppingToken);
                logger.LogInformation("收信 {Name}：沒有這個收信人，Cloudflare 上那一份刪掉（{Code}）", name, dropped.status_code);
                continue;
            }

            var raw = await cloudflare.ReadAsync($"/accounts/{accountId}/storage/kv/namespaces/{spaceId}/values/{Uri.EscapeDataString(name)}", stoppingToken);
            if (raw.content is null)
            {
                if (raw.status_code != 404)
                {
                    logger.LogWarning("收信 {Name}：拿不到（{Code} {Error}），下一輪再拿", name, raw.status_code, raw.body ?? raw.error);
                }

                continue;
            }

            using var stream = new MemoryStream(raw.content);
            var message = await MimeMessage.LoadAsync(stream, stoppingToken);

            var pictures = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            foreach (var part in message.BodyParts.OfType<MimePart>().Where(one => one.ContentType.MediaType.Equals("image", StringComparison.OrdinalIgnoreCase)))
            {
                if (part is not { ContentId: { Length: > 0 } id, Content: { } content })
                {
                    continue;
                }

                using var picture = new MemoryStream();
                await content.DecodeToAsync(picture, stoppingToken);
                pictures.TryAdd(id, $"data:{part.ContentType.MimeType.ToLowerInvariant()};base64,{Convert.ToBase64String(picture.ToArray())}");
            }

            var html = message.HtmlBody is { } page
                ? Regex.Replace(page, @"cid:([^""'\s>)]+)", link => pictures.GetValueOrDefault(Uri.UnescapeDataString(link.Groups[1].Value), link.Value), RegexOptions.IgnoreCase)
                : null;

            var files = new JsonArray();
            foreach (var entity in message.Attachments)
            {
                using var content = new MemoryStream();
                if (entity is MimePart part && part.Content is not null)
                {
                    await part.Content.DecodeToAsync(content, stoppingToken);
                }
                else if (entity is MessagePart attached && attached.Message is not null)
                {
                    await attached.Message.WriteToAsync(content, stoppingToken);
                }

                files.Add(new JsonObject
                {
                    ["filename"] = entity is MessagePart letter
                        ? (string.IsNullOrWhiteSpace(letter.Message?.Subject) ? "信件" : letter.Message!.Subject) + ".eml"
                        : entity.ContentDisposition?.FileName ?? entity.ContentType.Name ?? "附件",
                    ["content"] = Convert.ToBase64String(content.ToArray()),
                    ["content_type"] = entity.ContentType.MimeType,
                });
            }

            var from = message.From.Mailboxes.FirstOrDefault();
            store.InsertMailList([new Letter
            {
                letter_id = new Guid(MD5.HashData(Encoding.UTF8.GetBytes(name))),
                owner_id = ownerId,
                received_at = key["metadata"]?["at"] is JsonValue at && at.TryGetValue<long>(out var milliseconds)
                    ? DateTimeOffset.FromUnixTimeMilliseconds(milliseconds).UtcDateTime
                    : DateTime.UtcNow,
                sender = from is null
                    ? key["metadata"]?["from"]?.GetValue<string>() ?? string.Empty
                    : string.IsNullOrWhiteSpace(from.Name) ? from.Address : $"{from.Name} <{from.Address}>",
                recipients = [.. message.To.Mailboxes.Select(one => string.IsNullOrWhiteSpace(one.Name) ? one.Address : $"{one.Name} <{one.Address}>")],
                cc = message.Cc.Mailboxes.Any() ? [.. message.Cc.Mailboxes.Select(one => string.IsNullOrWhiteSpace(one.Name) ? one.Address : $"{one.Name} <{one.Address}>")] : null,
                reply_to = message.ReplyTo.Mailboxes.Any() ? [.. message.ReplyTo.Mailboxes.Select(one => one.Address)] : null,
                subject = message.Subject ?? string.Empty,
                body = (message.TextBody ?? string.Empty).Replace("\r\n", "\n"),
                html = html,
                files = files.ToJsonString(Json.Options),
                headers = new JsonObject(message.Headers.GroupBy(one => one.Field.ToLowerInvariant())
                    .Select(same => KeyValuePair.Create<string, JsonNode?>(same.Key, new JsonArray([.. same.Select(one => JsonValue.Create(one.Value.Replace("\0", string.Empty)))])))).ToJsonString(Json.Options),
            }]);

            var gone = await cloudflare.SendAsync(HttpMethod.Delete, $"/accounts/{accountId}/storage/kv/namespaces/{spaceId}/values/{Uri.EscapeDataString(name)}", null, stoppingToken);
            logger.LogInformation("收信 {Name}：寫進帳號 {Owner} 的收件匣（附件 {Files} 個），Cloudflare 上那一份刪掉（{Code}）", name, ownerId, files.Count, gone.status_code);
        }

        return new Round();
    }
}

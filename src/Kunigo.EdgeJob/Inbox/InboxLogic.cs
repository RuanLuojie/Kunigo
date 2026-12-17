using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using MimeKit;
using MimeKit.Text;
using Kunigo.EdgeJob.Connection;
using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信：收信程式存在 Cloudflare（Workers KV）的每一封信拿回來，寫進收信人 WebMail 的收件匣，寫好才把 Cloudflare 上那一份刪掉</summary>
public class InboxLogic(InboxStore store, ConnectionStore connections, CloudflareStore cloudflare, ILogger<InboxLogic> logger)
{
    #region 拿信

    /// <summary>把存在 Cloudflare 的信拿回來，一封一封寫進收信人的收件匣</summary>
    /// <remarks>
    /// 要用的 Cloudflare 設定（connection 那一列的 settings）：account_id。
    /// 一封信的鍵是 mail/公司信箱/信的代號；編號照鍵算，寫到一半停了、下一輪再拿到同一封也只有一封。
    /// 讀不到存信的地方、列不出信就丟出錯誤，這一輪算沒做，入口下一輪再來；單一封拿不到的跳過，下一輪再拿。
    /// </remarks>
    /// <param name="stoppingToken">程式結束</param>
    public async Task<Round> ReceiveMailListAsync(CancellationToken stoppingToken)
    {
        // Cloudflare 的連線資訊；沒設定或停用，這一輪不做
        var connection = connections.QueryConnectionItem("cloudflare");
        if (connection is not { is_active: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        // 信會進 WebMail 的每一個公司信箱和它是誰的；一個都沒有就沒有信存在 Cloudflare，不去拿
        var owners = store.QueryInboxItems();
        if (owners.Count == 0)
        {
            return new Round();
        }

        var accountId = JsonNode.Parse(connection.settings ?? "{}")?["account_id"]?.GetValue<string>()
            ?? throw new InvalidOperationException("connection.connection 的 cloudflare 那一列 settings 缺 account_id");

        // 存信的地方：名字是 kunigo-mail 的 Workers KV
        var spaces = await cloudflare.QueryNamespaceItemsAsync(connection, accountId, stoppingToken);
        var spaceId = (spaces.json?["result"] as JsonArray)?.FirstOrDefault(one => one?["title"]?.GetValue<string>() == Script.Namespace)?["id"]?.GetValue<string>()
            ?? throw new InvalidOperationException($"找不到存信的 Workers KV（{Script.Namespace}）：{spaces.status_code} {spaces.body ?? spaces.error}");

        // 等著拿的信，一輪最多 1000 封
        var keys = await cloudflare.QueryKeyItemsAsync(connection, accountId, spaceId, "mail/", stoppingToken);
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

            // 鍵是 mail/公司信箱/信的代號
            var name = key!["name"]!.GetValue<string>();
            var end = name.LastIndexOf('/');
            var to = end > "mail/".Length ? name["mail/".Length..end] : string.Empty;
            var owner = owners.FirstOrDefault(row => row.email == to);

            // 收信人已經刪除（或鍵不是一封信）：不寫，Cloudflare 上那一份刪掉
            if (owner?.account_id is not { } ownerId)
            {
                var dropped = await cloudflare.DeleteValueAsync(connection, accountId, spaceId, name, stoppingToken);
                logger.LogInformation("收信 {Name}：沒有這個收信人，Cloudflare 上那一份刪掉（{Code}）", name, dropped.status_code);
                continue;
            }

            // 這封信的原樣；列得到但剛刪掉的回 404，跳過；連不上的下一輪再拿
            var raw = await cloudflare.QueryValueItemAsync(connection, accountId, spaceId, name, stoppingToken);
            if (raw.content is null)
            {
                if (raw.status_code != 404)
                {
                    logger.LogWarning("收信 {Name}：拿不到（{Code} {Error}），下一輪再拿", name, raw.status_code, raw.body ?? raw.error);
                }

                continue;
            }

            // 拆開這封信
            using var stream = new MemoryStream(raw.content);
            var message = await MimeMessage.LoadAsync(stream, stoppingToken);

            // 內文：有純文字版就用它；只有 HTML 版的，拿掉標籤、樣式、指令碼，段落和換行的標籤換成換行
            var body = message.TextBody;
            if (body is null && message.HtmlBody is { } html)
            {
                var text = new StringBuilder();
                var tokenizer = new HtmlTokenizer(new StringReader(html)) { DecodeCharacterReferences = true };
                var hidden = false;
                while (tokenizer.ReadNextToken(out var token))
                {
                    if (token is HtmlTagToken tag)
                    {
                        if (tag.Id is HtmlTagId.Head or HtmlTagId.Title or HtmlTagId.Style or HtmlTagId.Script)
                        {
                            hidden = !tag.IsEndTag && !tag.IsEmptyElement;
                        }
                        else if (tag.Id is HtmlTagId.Br || (tag.IsEndTag && tag.Id is HtmlTagId.P or HtmlTagId.Div or HtmlTagId.TR or HtmlTagId.LI or HtmlTagId.Table
                                     or HtmlTagId.BlockQuote or HtmlTagId.H1 or HtmlTagId.H2 or HtmlTagId.H3 or HtmlTagId.H4 or HtmlTagId.H5 or HtmlTagId.H6))
                        {
                            text.Append('\n');
                        }
                    }
                    else if (token is HtmlDataToken data && token.Kind == HtmlTokenKind.Data && !hidden)
                    {
                        text.Append(Regex.Replace(data.Data, @"\s+", " "));
                    }
                }

                body = Regex.Replace(Regex.Replace(text.ToString(), @" *\n *", "\n"), @"\n{3,}", "\n\n").Trim();
            }

            // 附件：一個檔一個；夾帶的另一封信存成 .eml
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

            // 交給 mail 庫收下：寄件人、收件人、副本寫成「名稱 <信箱>」，沒有名稱的只寫信箱；收到的時刻是 Cloudflare 收到它的時刻；內文的換行一律 \n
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
                body = (body ?? string.Empty).Replace("\r\n", "\n"),
                files = files.ToJsonString(Json.Options),
            }]);

            // 寫好才把 Cloudflare 上那一份刪掉
            var gone = await cloudflare.DeleteValueAsync(connection, accountId, spaceId, name, stoppingToken);
            logger.LogInformation("收信 {Name}：寫進帳號 {Owner} 的收件匣（附件 {Files} 個），Cloudflare 上那一份刪掉（{Code}）", name, ownerId, files.Count, gone.status_code);
        }

        return new Round();
    }

    #endregion
}

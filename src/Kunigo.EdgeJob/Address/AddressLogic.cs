using System.Net.Http.Headers;
using System.Text;
using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Npgsql;
using Kunigo.EdgeJob.Connection;
using Kunigo.Job;
using Kunigo.EdgeJob.Inbox;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱轉寄：讓公司信箱、註冊用信箱收到的信轉到本人信箱，公司信箱的信也進 WebMail</summary>
public class AddressLogic(AddressStore store, ConnectionStore connections, CloudflareClient cloudflare, ILogger<AddressLogic> logger)
{
    /// <summary>交給 Cloudflare：把 vw_address 列出的轉寄規則、目的地、收信程式和對照放上 Cloudflare，每一次的開始和結果都寫回去</summary>
    public async Task<Round> SendAddressListAsync(CancellationToken stoppingToken)
    {
        if (connections.QueryConnectionItem("cloudflare") is not { usable: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        while (!stoppingToken.IsCancellationRequested && store.QueryAddressItem("todo") is { } row)
        {
            var labels = row.domain!.Split('.');
            var zone = new Reply();
            JsonNode? found = null;
            foreach (var name in Enumerable.Range(0, Math.Max(1, labels.Length - 1)).Select(skip => string.Join('.', labels.Skip(skip))))
            {
                zone = await cloudflare.SendAsync(HttpMethod.Get, $"/zones?name={Uri.EscapeDataString(name)}", null, stoppingToken);
                found = zone.json?["result"] is JsonArray { Count: > 0 } zones ? zones[0] : null;
                if (zone.status_code is null || found is not null)
                {
                    break;
                }
            }

            if (zone.status_code is null)
            {
                logger.LogWarning("收信位址 {Code}：查網域 {Domain} 連不上 Cloudflare（{Error}），下一輪再送", row.code, row.domain, zone.error);
                break;
            }

            try
            {
                store.InsertAddressList([new address { type = "start", action = row.action, code = row.code, attempt = row.attempt, domain = row.domain, local_part = row.local_part, forward_to = row.forward_to, enabled = row.enabled, note = row.note, expires_at = row.expires_at }]);
            }
            catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
            {
                continue;
            }

            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
            timeout.CancelAfter(TimeSpan.FromMinutes(2));
            Reply reply;

            try
            {
                var account = found?["account"]?["id"]?.GetValue<string>();
                var spaced = (row.path + row.payload).Contains("{namespace}");
                var space = new Reply { status_code = 200 };
                string? spaceId = null;
                if (found is not null && spaced)
                {
                    space = await cloudflare.SendAsync(HttpMethod.Get, $"/accounts/{account}/storage/kv/namespaces?per_page=100", null, timeout.Token);
                    spaceId = (space.json?["result"] as JsonArray)?.FirstOrDefault(one => one?["title"]?.GetValue<string>() == Script.Namespace)?["id"]?.GetValue<string>();
                    if (space.success && spaceId is null && row.action == "script")
                    {
                        space = await cloudflare.SendAsync(HttpMethod.Post, $"/accounts/{account}/storage/kv/namespaces", new JsonObject { ["title"] = Script.Namespace }, timeout.Token);
                        spaceId = space.json?["result"]?["id"]?.GetValue<string>();
                    }
                }

                var method = new HttpMethod(row.method!);
                var path = row.path!.Replace("{zone}", found?["id"]?.GetValue<string>()).Replace("{account}", account).Replace("{namespace}", spaceId);
                var payload = JsonNode.Parse((row.payload ?? "null").Replace("{namespace}", spaceId));

                var held = new Reply { status_code = 200 };
                JsonNode? same = null;
                for (var page = 1; found is not null && row.redo == true && method == HttpMethod.Post && row.action is "rule" or "destination" && same is null && page > 0;)
                {
                    held = await cloudflare.SendAsync(HttpMethod.Get, $"{path}?per_page=50&page={page}", null, timeout.Token);
                    var list = held.json?["result"] as JsonArray ?? [];
                    same = list.FirstOrDefault(one => row.action == "rule"
                        ? string.Concat(one?["name"]) == string.Concat(payload!["name"])
                        : string.Equals(string.Concat(one?["email"]), row.forward_to, StringComparison.OrdinalIgnoreCase));
                    page = list.Count == 50 ? page + 1 : 0;
                }

                if (found is null)
                {
                    reply = new Reply { status_code = zone.status_code is >= 200 and < 300 ? 404 : zone.status_code, body = zone.body };
                }
                else if (spaced && spaceId is null)
                {
                    reply = new Reply { status_code = space.status_code is >= 200 and < 300 ? 404 : space.status_code, body = space.body, error = space.error };
                }
                else if (held.status_code is not (>= 200 and < 300))
                {
                    reply = held;
                }
                else if (same is not null && row.action == "destination")
                {
                    reply = new Reply { status_code = 200, body = new JsonObject { ["success"] = true, ["result"] = same.DeepClone() }.ToJsonString(Json.Options) };
                }
                else if (row.action == "script")
                {
                    var module = payload!["main_module"]!.GetValue<string>();
                    var file = new StringContent(Script.Text, Encoding.UTF8);
                    file.Headers.ContentType = new MediaTypeHeaderValue("application/javascript+module");

                    using var form = new MultipartFormDataContent
                    {
                        { new StringContent(payload.ToJsonString(Json.Options), Encoding.UTF8, "application/json"), "metadata" },
                        { file, module, module },
                    };

                    reply = await cloudflare.SendFormAsync(HttpMethod.Put, path, form, timeout.Token);
                }
                else
                {
                    reply = await cloudflare.SendAsync(same is null ? method : HttpMethod.Put, same is null ? path : $"{path}/{same["id"]}", payload, timeout.Token);
                }
            }
            catch (OperationCanceledException) when (!stoppingToken.IsCancellationRequested)
            {
                reply = new Reply { error = "Cloudflare 兩分鐘內沒有做完" };
            }

            if (reply.status_code is null)
            {
                logger.LogWarning("收信位址 {Code} 第 {Attempt} 次：連不上 Cloudflare（{Error}），過了時限再送", row.code, row.attempt, reply.error);
                continue;
            }

            store.InsertAddressList([new address { type = "result", code = row.code, attempt = row.attempt, domain = row.domain, status_code = reply.status_code, response = reply.body ?? "null" }]);
            logger.LogInformation("收信位址 {Code} 第 {Attempt} 次（{Action}）：Cloudflare 回 {Status}", row.code, row.attempt, row.action, reply.status_code);
        }

        return new Round();
    }
}

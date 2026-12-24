using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Npgsql;
using Kunigo.EdgeJob.Connection;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Firewall;

/// <summary>防火牆：讓 Cloudflare 那一層照 Kunigo 同一份黑名單和偵測規則擋</summary>
public class FirewallLogic(FirewallStore store, ConnectionStore connections, CloudflareClient cloudflare, ILogger<FirewallLogic> logger)
{
    /// <summary>自己的規則：Kunigo 放上去的規則 ref 都是這個開頭，別的是管理員自己的，不動</summary>
    private const string Own = "kunigo_";

    /// <summary>放上去：vw_firewall 說該放的，一樣一樣放上 Cloudflare，每一次的開始和結果都寫回去</summary>
    public async Task<Round> PlaceAsync(CancellationToken stoppingToken)
    {
        if (connections.QueryConnectionItem("cloudflare") is not { reachable: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        while (!stoppingToken.IsCancellationRequested && store.QueryDueItem() is { } work)
        {
            try
            {
                store.InsertFirewallList([new firewall { type = "start", code = work.code, attempt = work.attempt, cf_account_id = work.cf_account_id, hash = work.hash, made_at = work.made_at, expires_at = work.expires_at }]);
            }
            catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
            {
                continue;
            }

            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
            timeout.CancelAfter(TimeSpan.FromMinutes(2));

            var result = new firewall { type = "result", code = work.code, attempt = work.attempt, cf_account_id = work.cf_account_id, outcome = "done" };
            var found = new List<firewall>();
            var payload = JsonNode.Parse(work.payload!)!;

            var ask = async (HttpMethod method, string path, JsonNode? body) =>
            {
                var reply = await cloudflare.SendAsync(method, path, body, timeout.Token);
                return reply.success ? reply.json!["result"] : throw new RefusedException(reply);
            };

            try
            {
                switch (work.kind)
                {
                    case "zones":
                        var pages = 1;
                        for (var page = 1; page <= pages; page++)
                        {
                            var reply = await cloudflare.SendAsync(HttpMethod.Get, $"/zones?account.id={work.cf_account_id}&per_page=50&page={page}", null, timeout.Token);
                            var zones = reply.success ? reply.json!["result"]!.AsArray() : throw new RefusedException(reply);
                            pages = reply.json!["result_info"]?["total_pages"]?.GetValue<int>() ?? 1;
                            found.AddRange(zones.Select(zone => new firewall { type = "zone", code = work.code, attempt = work.attempt, cf_account_id = work.cf_account_id, zone_id = zone!["id"]!.GetValue<string>(), zone_name = zone["name"]!.GetValue<string>() }));
                        }

                        break;

                    case "list":
                        var lists = $"/accounts/{work.cf_account_id}/rules/lists";
                        var ours = (await ask(HttpMethod.Get, lists, null) as JsonArray ?? []).Where(one => string.Concat(one!["kind"]) == "ip").ToList();
                        found.AddRange(ours.Select(one => new firewall { type = "list", code = work.code, attempt = work.attempt, cf_account_id = work.cf_account_id, list_name = string.Concat(one!["name"]), item_count = one["num_items"]?.GetValue<int>() ?? 0 }));
                        var list = ours.FirstOrDefault(one => string.Concat(one!["name"]) == string.Concat(payload["name"]))
                            ?? await ask(HttpMethod.Post, lists, new JsonObject { ["name"] = payload["name"]!.DeepClone(), ["kind"] = "ip", ["description"] = payload["description"]!.DeepClone() });
                        found.Clear();
                        var operation = (await ask(HttpMethod.Put, $"{lists}/{list!["id"]}/items", payload["items"]!))!["operation_id"];

                        for (var state = "pending"; state != "completed";)
                        {
                            await Task.Delay(TimeSpan.FromSeconds(1), timeout.Token);
                            var reply = await cloudflare.SendAsync(HttpMethod.Get, $"{lists}/bulk_operations/{operation}", null, timeout.Token);
                            state = reply.success ? string.Concat(reply.json!["result"]!["status"]) : throw new RefusedException(reply);
                            if (state == "failed")
                            {
                                throw new RefusedException(reply);
                            }
                        }

                        break;

                    default:
                        var rulesets = $"/zones/{work.zone_id}/rulesets";
                        var door = $"{rulesets}/phases/{payload["phase"]}/entrypoint";
                        var wanted = payload["rules"]!.AsArray().Select(rule => rule!.DeepClone().AsObject()).ToList();
                        var entry = await cloudflare.SendAsync(HttpMethod.Get, door, null, timeout.Token);
                        if (!entry.success && entry.status_code != 404)
                        {
                            throw new RefusedException(entry);
                        }

                        var held = (entry.json?["result"]?["rules"] as JsonArray ?? []).Select(rule => rule!).ToList();
                        var mine = held.Where(rule => string.Concat(rule["ref"]).StartsWith(Own, StringComparison.Ordinal)).ToList();

                        if (payload["execute"] is { } execute && wanted.Count > 0)
                        {
                            var managed = (await ask(HttpMethod.Get, rulesets, null) as JsonArray ?? []).FirstOrDefault(one => string.Concat(one!["kind"]) == "managed" && string.Concat(one["name"]) == string.Concat(execute))
                                ?? throw new RefusedException(new Reply { status_code = 404, error = $"Cloudflare 上找不到「{execute}」" });
                            wanted.ForEach(rule => rule["action_parameters"] = new JsonObject { ["id"] = managed["id"]!.DeepClone() });
                            if (held.Except(mine).Any(rule => string.Concat(rule["action_parameters"]?["id"]) == string.Concat(managed["id"])))
                            {
                                wanted.Clear();
                            }
                        }

                        if (!entry.success)
                        {
                            if (wanted.Count > 0)
                            {
                                wanted.ForEach(rule => rule.Remove("position"));
                                await ask(HttpMethod.Put, door, new JsonObject { ["rules"] = new JsonArray([.. wanted]) });
                            }

                            break;
                        }

                        var rules = $"{rulesets}/{entry.json!["result"]!["id"]}/rules";
                        foreach (var old in mine.Where(rule => wanted.All(one => string.Concat(one["ref"]) != string.Concat(rule["ref"]))))
                        {
                            await ask(HttpMethod.Delete, $"{rules}/{old["id"]}", null);
                        }

                        foreach (var rule in wanted)
                        {
                            var same = mine.FirstOrDefault(one => string.Concat(one["ref"]) == string.Concat(rule["ref"]));
                            await ask(same is null ? HttpMethod.Post : HttpMethod.Patch, same is null ? rules : $"{rules}/{same["id"]}", rule);
                        }

                        break;
                }
            }
            catch (RefusedException error)
            {
                result.outcome = error.Outcome;
                result.status_code = error.Reply.status_code;
                result.reason = error.Message;
            }
            catch (OperationCanceledException) when (!stoppingToken.IsCancellationRequested)
            {
                result.outcome = "lost";
                result.reason = "Cloudflare 兩分鐘內沒有做完";
            }

            store.InsertFirewallList([.. found, result]);
            logger.LogInformation("防火牆 {Code} 第 {Attempt} 次：{Outcome} {Reason}", work.code, work.attempt, result.outcome, result.reason);
        }

        return new Round { wake_at = store.QueryFirewallItem("wake")?.wake_at };
    }
}

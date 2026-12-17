using System.Text.Json.Nodes;
using Kunigo.EdgeJob.Connection;
using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Block;

/// <summary>黑名單同步（Cloudflare）：黑名單和看請求內容的偵測規則變了，Cloudflare 那一層也跟著擋</summary>
public class BlockLogic(BlockStore store, ConnectionStore connections, CloudflareStore cloudflare, ILogger<BlockLogic> logger)
{
    #region 同步

    /// <summary>整份換掉 Cloudflare 的 IP 清單，並換掉每個網域擋黑名單、擋請求內容那兩條規則的條件</summary>
    /// <remarks>
    /// 要用的 Cloudflare 設定（connection 那一列的 settings）：account_id、block_list_id（IP 清單編號）、block_rule_ref（每個網域自訂規則裡擋黑名單那一條的 ref）、detect_rule_ref（擋請求內容那一條的 ref；沒有啟用中的內容規則時關掉那一條）。
    /// Cloudflare 有任何一步沒做成就丟出錯誤，這一次算沒同步，入口下一輪再整份重做。
    /// 回的 wake_at 是名單上下一筆到期的時刻，到時再同步一次。
    /// </remarks>
    /// <param name="stoppingToken">程式結束</param>
    public async Task<Round> SyncAsync(CancellationToken stoppingToken)
    {
        // Cloudflare 的連線資訊；沒設定或停用，這一塊不做
        var connection = connections.QueryConnectionItem("cloudflare");
        if (connection is not { is_active: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        var settings = JsonNode.Parse(connection.settings ?? "{}");
        var accountId = settings?["account_id"]?.GetValue<string>() ?? throw new InvalidOperationException("connection.connection 的 cloudflare 那一列 settings 缺 account_id");
        var listId = settings?["block_list_id"]?.GetValue<string>() ?? throw new InvalidOperationException("connection.connection 的 cloudflare 那一列 settings 缺 block_list_id");
        var ruleRef = settings?["block_rule_ref"]?.GetValue<string>() ?? throw new InvalidOperationException("connection.connection 的 cloudflare 那一列 settings 缺 block_rule_ref");
        var detectRef = settings?["detect_rule_ref"]?.GetValue<string>() ?? throw new InvalidOperationException("connection.connection 的 cloudflare 那一列 settings 缺 detect_rule_ref");

        // 黑名單交給 Cloudflare 的形狀：IP 清單的全部項目、兩條規則各自的條件（擋請求內容那一條沒有條件就關掉）、下一筆到期
        var edges = store.QueryBlockEdgeItems();
        var items = JsonNode.Parse(edges.First(row => row.type == "items").items ?? "[]")!;
        var conditions = new Dictionary<string, string?>
        {
            [ruleRef] = edges.First(row => row.type == "rule").expression,
            [detectRef] = edges.FirstOrDefault(row => row.type == "detect")?.expression,
        };
        var wakeAt = edges.FirstOrDefault(row => row.type == "wake")?.wake_at;

        // 網域裡缺這兩條時要建的樣子：動作都是擋；沒有條件的那一條先放一個碰不到的條件、關著
        var blank = new Dictionary<string, JsonObject>
        {
            [ruleRef] = new() { ["ref"] = ruleRef, ["description"] = "黑名單：block_list 還擋著的位址、網段、國家、裝置字串、路徑（Kunigo.EdgeJob 同步）", ["action"] = "block" },
            [detectRef] = new() { ["ref"] = detectRef, ["description"] = "擋請求內容：啟用中、要擋的看請求內容偵測規則（Kunigo.EdgeJob 同步）", ["action"] = "block" },
        };
        foreach (var (key, rule) in blank)
        {
            rule["expression"] = conditions[key] ?? "(http.request.uri.path contains \"/kunigo-rule-off\")";
            rule["enabled"] = conditions[key] is not null;
        }

        // 整份換掉 IP 清單
        var list = await cloudflare.ReplaceListItemsAsync(connection, accountId, listId, items, stoppingToken);
        if (!list.success)
        {
            throw new InvalidOperationException($"換掉 IP 清單沒做成：{list.status_code} {list.body ?? list.error}");
        }

        // 帳號底下的每一個網域（一頁 50 個，讀到最後一頁）
        var zones = new List<string>();
        var page = 1;
        int pages;
        do
        {
            var reply = await cloudflare.QueryZoneItemsAsync(connection, accountId, page, stoppingToken);
            if (!reply.success)
            {
                throw new InvalidOperationException($"讀帳號的網域沒做成：{reply.status_code} {reply.body ?? reply.error}");
            }

            zones.AddRange((reply.json!["result"] as JsonArray ?? []).Select(zone => zone!["id"]!.GetValue<string>()));
            pages = reply.json!["result_info"]?["total_pages"]?.GetValue<int>() ?? 1;
            page++;
        }
        while (page <= pages);

        // 每個網域裡 ref 是 block_rule_ref、detect_rule_ref 的那兩條，換成新的條件；沒有條件的那一條照舊的條件、關掉；網域裡缺哪一條就建哪一條
        var changed = 0;
        var added = 0;
        foreach (var zone in zones)
        {
            // 網域還沒有任何自訂規則：建它的自訂規則組，連同兩條
            var ruleset = await cloudflare.QueryRulesetItemAsync(connection, zone, stoppingToken);
            if (ruleset.status_code == 404)
            {
                var created = await cloudflare.InsertRulesetAsync(connection, zone, [.. blank.Values.Select(rule => rule.DeepClone())], stoppingToken);
                if (!created.success)
                {
                    throw new InvalidOperationException($"建網域 {zone} 的自訂規則沒做成：{created.status_code} {created.body ?? created.error}");
                }

                added += blank.Count;
                continue;
            }

            if (!ruleset.success)
            {
                throw new InvalidOperationException($"讀網域 {zone} 的自訂規則沒做成：{ruleset.status_code} {ruleset.body ?? ruleset.error}");
            }

            // 網域裡缺的那幾條：加在規則組最後面
            var rules = ruleset.json!["result"]?["rules"] as JsonArray ?? [];
            foreach (var key in blank.Keys.Where(key => !rules.Any(rule => rule?["ref"]?.GetValue<string>() == key)))
            {
                var inserted = await cloudflare.InsertRuleAsync(connection, zone, ruleset.json!["result"]!["id"]!.GetValue<string>(), blank[key].DeepClone(), stoppingToken);
                if (!inserted.success)
                {
                    throw new InvalidOperationException($"在網域 {zone} 建規則 {key} 沒做成：{inserted.status_code} {inserted.body ?? inserted.error}");
                }

                added++;
            }

            // 已經有的：換成新的條件
            foreach (var rule in rules.Where(rule => conditions.ContainsKey(rule?["ref"]?.GetValue<string>() ?? string.Empty)))
            {
                var patched = await cloudflare.UpdateRuleAsync(connection, zone, ruleset.json!["result"]!["id"]!.GetValue<string>(), rule!["id"]!.GetValue<string>(), new JsonObject
                {
                    ["ref"] = rule["ref"]?.DeepClone(),
                    ["description"] = rule["description"]?.DeepClone(),
                    ["action"] = rule["action"]?.DeepClone(),
                    ["expression"] = conditions[rule["ref"]!.GetValue<string>()] ?? rule["expression"]?.GetValue<string>(),
                    ["enabled"] = conditions[rule["ref"]!.GetValue<string>()] is not null,
                }, stoppingToken);
                if (!patched.success)
                {
                    throw new InvalidOperationException($"換網域 {zone} 的規則條件沒做成：{patched.status_code} {patched.body ?? patched.error}");
                }

                changed++;
            }
        }

        logger.LogInformation("黑名單同步：IP 清單 {Items} 項，{Zones} 個網域換了 {Rules} 條規則、建了 {Added} 條；下一筆到期 {WakeAt}", (items as JsonArray)?.Count, zones.Count, changed, added, wakeAt);

        return new Round { wake_at = wakeAt };
    }

    #endregion
}

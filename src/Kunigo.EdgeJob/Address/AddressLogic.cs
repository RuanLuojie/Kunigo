using Kunigo.EdgeJob.Connection;
using System.Text.Json.Nodes;
using Models.Edge;
using Kunigo.EdgeJob.Core;
using Kunigo.EdgeJob.Inbox;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱和註冊用信箱的轉寄（Cloudflare Email Routing）、公司信箱收信要放上 Cloudflare 的收信程式和對照：vw_address 算好要送的每一筆，一筆一筆交給 Cloudflare，把回覆寫回去</summary>
public class AddressLogic(AddressStore store, ConnectionStore connections, CloudflareStore cloudflare, ILogger<AddressLogic> logger)
{
    #region 交給 Cloudflare

    /// <summary>vw_address 列出的每一筆交給 Cloudflare，回覆原樣寫回那一筆</summary>
    /// <remarks>
    /// 還沒寫過的先寫一筆（沒有回覆），再送；送到一半停了的，下一輪 vw_address 會再列出來。
    /// 先用網域向 Cloudflare 查 zone 與帳號（子網域查不到就往上一層查到主網域），填進 vw_address 算好的路徑（{zone}、{account}），照它的方法、內容送出。
    /// Cloudflare 回什麼（含 4xx、5xx）都原樣寫回；連不上、逾時不寫，下一輪再送。
    /// 查不到網域的 zone 時不送，寫 404 與查 zone 的回覆，管理畫面看得到原因。
    /// 路徑或內容裡有 {namespace} 的（收信程式、對照）：填上名字是 kunigo-mail 的 Workers KV 的識別碼；放收信程式時還沒有就先建一個；找不到時不送，寫 404 與找它的回覆。
    /// 放收信程式（script）：vw_address 算好的是設定，原始碼由這支程式附上。
    /// 對照（forward）記成功之後：vw_address 照「這一筆規則是對照記好之後才寫的」認定它交給了收信程式，所以還沒送的那幾筆丟掉、重新查一次再接著送。
    /// </remarks>
    /// <param name="stoppingToken">程式結束</param>
    public async Task<Round> SendAddressListAsync(CancellationToken stoppingToken)
    {
        // Cloudflare 的連線資訊；沒設定或停用，這一輪不做
        var connection = connections.QueryConnectionItem("cloudflare");
        if (connection is not { is_active: true })
        {
            return new Round { configured = false, missing = "cloudflare" };
        }

        // 要送的每一筆，照先後（同一個人先登記本人信箱、記對照、再建轉寄規則）
        var rows = new Queue<vw_address>(store.QueryAddressItems());
        while (rows.TryDequeue(out var row))
        {
            if (stoppingToken.IsCancellationRequested)
            {
                break;
            }

            // 還沒寫過的先寫一筆：之後的回覆寫回它，送到一半停了也查得到
            var sent = new address
            {
                id = row.id ?? Guid.Empty,
                type = row.type!,
                domain = row.domain!,
                local_part = row.local_part,
                forward_to = row.forward_to,
                enabled = row.enabled,
                note = row.note,
            };
            if (row.id is null)
            {
                store.InsertAddressList([sent]);
            }

            // 用網域查 zone 與它的帳號：先查整個網域，查不到就拿掉最前面一段再查（註冊用信箱開在子網域上，zone 是主網域）；連不上就留到下一輪
            var labels = row.domain!.Split('.');
            var zone = new Reply();
            JsonNode? found = null;
            foreach (var name in Enumerable.Range(0, Math.Max(1, labels.Length - 1)).Select(skip => string.Join('.', labels.Skip(skip))))
            {
                zone = await cloudflare.QueryZoneItemAsync(connection, name, stoppingToken);
                found = zone.json?["result"] is JsonArray { Count: > 0 } zones ? zones[0] : null;
                if (zone.status_code is null || found is not null)
                {
                    break;
                }
            }

            if (zone.status_code is null)
            {
                logger.LogWarning("收信位址 {Id}：查網域 {Domain} 連不上 Cloudflare（{Error}），下一輪再送", sent.id, row.domain, zone.error);
                continue;
            }

            // 路徑或內容裡有 {namespace}：找名字是 kunigo-mail 的 Workers KV；放收信程式時還沒有就建一個；連不上就留到下一輪
            var account = found?["account"]?["id"]?.GetValue<string>();
            var spaced = (row.path + row.payload).Contains("{namespace}");
            var space = new Reply();
            string? spaceId = null;
            if (found is not null && spaced)
            {
                space = await cloudflare.QueryNamespaceItemsAsync(connection, account ?? string.Empty, stoppingToken);
                spaceId = (space.json?["result"] as JsonArray)?.FirstOrDefault(one => one?["title"]?.GetValue<string>() == Script.Namespace)?["id"]?.GetValue<string>();
                if (space.success && spaceId is null && row.type == "script")
                {
                    space = await cloudflare.InsertNamespaceAsync(connection, account ?? string.Empty, Script.Namespace, stoppingToken);
                    spaceId = space.json?["result"]?["id"]?.GetValue<string>();
                }

                if (space.status_code is null)
                {
                    logger.LogWarning("收信位址 {Id}：找存信的 Workers KV 連不上 Cloudflare（{Error}），下一輪再送", sent.id, space.error);
                    continue;
                }
            }

            // 照 vw_address 的方法、路徑、內容送出（收信程式另外附上原始碼）；查不到 zone、找不到 Workers KV 就不送，記 404 與那一次查的回覆
            var path = row.path!.Replace("{zone}", found?["id"]?.GetValue<string>()).Replace("{account}", account).Replace("{namespace}", spaceId);
            var payload = JsonNode.Parse((row.payload ?? "null").Replace("{namespace}", spaceId));
            Reply reply;
            if (found is null)
            {
                reply = new Reply { status_code = zone.status_code is >= 200 and < 300 ? 404 : zone.status_code, body = zone.body };
            }
            else if (spaced && spaceId is null)
            {
                reply = new Reply { status_code = space.status_code is >= 200 and < 300 ? 404 : space.status_code, body = space.body };
            }
            else if (row.type == "script")
            {
                reply = await cloudflare.SendScriptAsync(connection, path, payload!, Script.Text, stoppingToken);
            }
            else
            {
                reply = await cloudflare.SendAddressAsync(connection, row.method!, path, payload, stoppingToken);
            }

            if (reply.status_code is null)
            {
                logger.LogWarning("收信位址 {Id}：送 Cloudflare 連不上（{Error}），下一輪再送", sent.id, reply.error);
                continue;
            }

            // Cloudflare 的回覆原樣寫回這一筆
            sent.status_code = reply.status_code;
            sent.response = reply.body ?? "null";
            store.InsertAddressList([sent]);

            logger.LogInformation("收信位址 {Id}（{Type} {LocalPart}@{Domain}）：Cloudflare 回 {Code}", sent.id, row.type, row.local_part, row.domain, reply.status_code);

            // 對照記好了：後面那幾筆是記好之前算的（規則還是轉寄），重新查一次，規則才會算成交給收信程式
            if (row.type == "forward" && reply.status_code is >= 200 and < 300)
            {
                rows = new Queue<vw_address>(store.QueryAddressItems());
            }
        }

        return new Round();
    }

    #endregion
}

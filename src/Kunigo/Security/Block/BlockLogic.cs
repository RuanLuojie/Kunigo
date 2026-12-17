using System.Net;
using System.Text.Json;
using System.Text.Json.Nodes;
using Models.Event;
using Kunigo.Security.Audit;

namespace Kunigo.Security.Block;

/// <summary>封鎖判斷：黑名單的每一種對這次請求同名的那一項，與中了的偵測規則</summary>
public static class BlockLogic
{
    /// <summary>本次請求符合的封鎖理由；不在名單上為零筆</summary>
    /// <param name="blocks">封鎖名單（vw_block）</param>
    /// <param name="matches">這個請求的內容中了、要擋的偵測規則名稱（資料庫比對）</param>
    /// <param name="visit">這次請求送來的每一項</param>
    public static List<string> Blocked(IReadOnlyCollection<vw_block> blocks, IReadOnlyCollection<string> matches, AuditLogic.Visit visit)
    {
        // 這次請求的每一項，名字同黑名單的種類；ip 比位址，network 比網段包不包含位址
        var facts = JsonSerializer.SerializeToNode(visit)!.AsObject();
        facts["ip"] = Convert.ToString(visit.ip_address);

        return [.. blocks
            .Where(block => (block.type is not null && facts[block.type] is JsonNode fact && fact.ToString() == block.value)
                || (block.type == "network" && visit.ip_address is not null && IPNetwork.TryParse(block.value, out var network) && network.Contains(visit.ip_address)))
            .Select(block => block.reason ?? string.Empty)
            .Concat(matches)];
    }
}

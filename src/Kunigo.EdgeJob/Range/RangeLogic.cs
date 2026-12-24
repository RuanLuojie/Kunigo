using System.Globalization;
using System.Net;
using Models.Shared;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Range;

/// <summary>IP 範圍：讓站台查得到一個 IP 是哪一國的、哪一家網路的</summary>
public class RangeLogic(RangeStore store, ILogger<RangeLogic> logger)
{
    /// <summary>放進資料庫：跟著這一版出去的每一份，還沒放過的換上去</summary>
    public async Task<Round> SaveRangeListAsync(CancellationToken stoppingToken)
    {
        var held = store.QueryItems("batch").Select(row => row.source).ToHashSet();
        foreach (var path in store.QueryFiles().Where(path => !held.Contains(RangeStore.Source(path))))
        {
            var source = RangeStore.Source(path);
            var lines = await store.ReadFileAsync(path, stoppingToken);
            List<ip_range> rows = source.StartsWith("dbip-country", StringComparison.Ordinal)
                ? [.. lines
                    .Select(line => line.Split(','))
                    .Where(cells => cells[2] != "ZZ")
                    .Select(cells => new ip_range { type = "country", first_ip = IPAddress.Parse(cells[0]), last_ip = IPAddress.Parse(cells[1]), country = cells[2], source = source })]
                : [.. lines
                    .Select(line => line.Split(',', 4))
                    .Select(cells => new ip_range { type = "network", first_ip = IPAddress.Parse(cells[0]), last_ip = IPAddress.Parse(cells[1]), asn = long.Parse(cells[2], CultureInfo.InvariantCulture), name = cells[3].Trim('"').Replace("\"\"", "\"", StringComparison.Ordinal), source = source })];

            await store.InsertIpRangeListAsync(rows.Append(new ip_range { type = "batch", source = source }), rows[0].type, stoppingToken);
            logger.LogInformation("IP 範圍：換上 {Source}，{Count} 段", source, rows.Count);
            GC.Collect(GC.MaxGeneration, GCCollectionMode.Aggressive, blocking: true, compacting: true);
        }

        return new Round();
    }
}

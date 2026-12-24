using System.IO.Compression;
using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.EdgeJob.Range;

/// <summary>IP 範圍資料存取：讀跟著程式出去的檔、讀 vw_ip_range、寫 ip_range</summary>
public class RangeStore(SharedDbContext db, IHostEnvironment environment)
{
    /// <summary>一次寫幾列：七十幾萬段分批送</summary>
    private const int PartSize = 50_000;

    #region 統一的查詢來源

    /// <summary>查詢來源：放好的每一份</summary>
    private IQueryable<vw_ip_range> ValidRows => db.vw_ip_ranges;

    #endregion

    #region 專用查詢方法

    /// <summary>查列表：照種類列出每一份</summary>
    public List<vw_ip_range> QueryItems(string type) => [.. ValidRows.Where(row => row.type == type).OrderBy(row => row.id)];

    /// <summary>檔的列表：跟著程式出去的每一份</summary>
    public List<string> QueryFiles() => [.. Directory.EnumerateFiles(Path.Combine(environment.ContentRootPath, "Range"), "*.csv.gz").Order(StringComparer.Ordinal)];

    /// <summary>哪一份：檔名去掉副檔名，例：dbip-country-lite-2026-12</summary>
    public static string Source(string path) => Path.GetFileName(path).Replace(".csv.gz", string.Empty, StringComparison.Ordinal);

    /// <summary>讀檔：解開一份，交出每一行</summary>
    public async Task<List<string>> ReadFileAsync(string path, CancellationToken cancellationToken)
    {
        using var reader = new StreamReader(new GZipStream(File.OpenRead(path), CompressionMode.Decompress));
        var lines = new List<string>();
        while (await reader.ReadLineAsync(cancellationToken) is { } line)
        {
            lines.Add(line);
        }

        return lines;
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫 IP 範圍：有範圍的先把同一種舊的整批刪掉再寫，跟這一份的紀錄一起算數；中途失敗就留著原本那一份</summary>
    public async Task InsertIpRangeListAsync(IEnumerable<ip_range> rows, string? replaced, CancellationToken cancellationToken)
    {
        db.Database.SetCommandTimeout(TimeSpan.FromMinutes(10));
        await using var held = await db.Database.BeginTransactionAsync(cancellationToken);
        await db.ip_ranges.Where(row => row.type == replaced).ExecuteDeleteAsync(cancellationToken);

        foreach (var part in rows.Chunk(PartSize))
        {
            await db.Database.ExecuteSqlAsync($"""
                INSERT INTO ip_range.ip_range (type, first_ip, last_ip, country, asn, name, source)
                SELECT * FROM unnest({part.Select(row => row.type).ToArray()}, {part.Select(row => row.first_ip).ToArray()}, {part.Select(row => row.last_ip).ToArray()}, {part.Select(row => row.country).ToArray()}, {part.Select(row => row.asn).ToArray()}, {part.Select(row => row.name).ToArray()}, {part.Select(row => row.source).ToArray()})
                """, cancellationToken);
        }

        await held.CommitAsync(cancellationToken);
    }

    #endregion
}

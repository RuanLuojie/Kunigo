using Kunigo.Job;

namespace Kunigo.EdgeJob.Range;

/// <summary>IP 範圍的入口：讓資料庫裡的國家、網路資料是跟著這一版出去的那一份</summary>
public class RangeWorker(IServiceScopeFactory scopes, RoundWorker.RoundSettings settings, ILogger<RangeWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "IP 範圍";

    /// <summary>要聽的通知：沒有，定時自己看</summary>
    protected override IEnumerable<NoticeSource> Channels => [];

    /// <summary>做一輪：把還沒放過的每一份換上</summary>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<RangeService>().SaveRangeListAsync(stoppingToken);
}

using Kunigo.Database;
using Kunigo.EdgeJob.Core;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Firewall;

/// <summary>防火牆的入口：黑名單、偵測規則、連線變了，或名單上有一筆到期時，讓 Cloudflare 跟著換</summary>
public class FirewallWorker(IServiceScopeFactory scopes, DatabaseSettings database, RoundWorker.RoundSettings settings, ILogger<FirewallWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "防火牆";

    /// <summary>要聽的通知：block_changed</summary>
    protected override IEnumerable<NoticeSource> Channels =>
        [new NoticeSource { connection_string = database.Listening("shared"), account_sql = AccountConnection.Sql, channel = "block_changed" }];

    /// <summary>放一輪：把該放的每一樣放上 Cloudflare</summary>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<FirewallService>().PlaceAsync(stoppingToken);
}

using Kunigo.Job;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare 授權的入口：權杖快到期時換一把新的</summary>
public class ConnectionWorker(IServiceScopeFactory scopes, RoundWorker.RoundSettings settings, ILogger<ConnectionWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "Cloudflare 授權";

    /// <summary>要聽的通知：沒有，定時自己看</summary>
    protected override IEnumerable<NoticeSource> Channels => [];

    /// <summary>換一輪：把快到期的換新</summary>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<ConnectionService>().RenewAsync(stoppingToken);
}

using Kunigo.Job;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信的入口：每 120 秒把存在 Cloudflare 的信拿回來</summary>
public class InboxWorker(IServiceScopeFactory scopes, ILogger<InboxWorker> logger)
    : RoundWorker(scopes, new RoundSettings { Seconds = 120 }, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "公司信箱收信";

    /// <summary>要聽的通知：不聽，信存在 Cloudflare，資料庫不知道有新信</summary>
    protected override IEnumerable<NoticeSource> Channels => [];

    /// <summary>拿一輪：把存在 Cloudflare 的信收進收件匣</summary>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<InboxService>().ReceiveMailListAsync(stoppingToken);
}

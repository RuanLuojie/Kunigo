using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信的入口：不聽通知，每隔一段時間（設定 Inbox:Seconds，120 秒）醒一次，把存在 Cloudflare 的信拿回來</summary>
public class InboxWorker(IServiceScopeFactory scopes, InboxWorker.InboxSettings settings, ILogger<InboxWorker> logger)
    : RoundWorker(scopes, new RoundSettings { Seconds = settings.Seconds }, logger)
{
    /// <summary>這一塊的名字</summary>
    protected override string Name => "公司信箱收信";

    /// <summary>不聽通知：信存在 Cloudflare，資料庫不會知道有新信</summary>
    protected override IEnumerable<(string ConnectionString, string Channel)> Channels => [];

    /// <summary>拿一輪</summary>
    /// <param name="services">這一輪的 DI 範圍</param>
    /// <param name="woken">是不是被通知叫醒</param>
    /// <param name="stoppingToken">程式結束</param>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<InboxService>().ReceiveMailListAsync(stoppingToken);

    #region 模型

    /// <summary>多久去 Cloudflare 拿一次信（Inbox，啟動時讀一次）</summary>
    public class InboxSettings
    {
        /// <summary>隔幾秒拿一次；Workers KV 免費方案一天能列 1000 次，120 秒一天 720 次</summary>
        public int Seconds { get; set; } = 120;
    }

    #endregion
}

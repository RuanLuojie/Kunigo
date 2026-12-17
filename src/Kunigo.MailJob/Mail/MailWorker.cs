using Kunigo.MailJob.Core;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信的入口：mail 庫有信寫進來、管理員要重寄、寄件服務改了（mail_queued）就醒，沒通知也每 60 秒醒一次</summary>
public class MailWorker(IServiceScopeFactory scopes, Databases databases, RoundWorker.RoundSettings settings, ILogger<MailWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>這一塊的名字</summary>
    protected override string Name => "寄信";

    /// <summary>聽 mail 庫的 mail_queued</summary>
    protected override IEnumerable<(string ConnectionString, string Channel)> Channels =>
        [(databases.Listening(Databases.Mail), "mail_queued")];

    /// <summary>寄一輪</summary>
    /// <param name="services">這一輪的 DI 範圍</param>
    /// <param name="woken">是不是被通知叫醒</param>
    /// <param name="stoppingToken">程式結束</param>
    protected override async Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken)
    {
        await services.GetRequiredService<MailService>().SendQueuedAsync(stoppingToken);

        return new Round();
    }
}

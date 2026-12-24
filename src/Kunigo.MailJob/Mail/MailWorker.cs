using Kunigo.Database;
using Kunigo.MailJob.Core;
using Kunigo.Job;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信的入口：有信排進來、管理員要重寄、寄件服務改了就醒來寄，每一輪順便把 Resend 的權杖換新</summary>
public class MailWorker(IServiceScopeFactory scopes, DatabaseSettings database, RoundWorker.RoundSettings settings, ILogger<MailWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "寄信";

    /// <summary>要聽的通知：mail_queued</summary>
    protected override IEnumerable<NoticeSource> Channels =>
        [new NoticeSource { connection_string = database.Listening("shared"), account_sql = AccountConnection.Sql, channel = "mail_queued" }];

    /// <summary>寄一輪：先把快到期的 Resend 權杖換新，再把排著的信寄出去</summary>
    protected override async Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken)
    {
        var mail = services.GetRequiredService<MailService>();
        await mail.RenewAsync(stoppingToken);
        await mail.SendQueuedAsync(stoppingToken);

        return new Round();
    }
}

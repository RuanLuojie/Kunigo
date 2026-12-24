using Kunigo.Job;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信：把入口的叫醒交給 InboxLogic</summary>
public class InboxService(InboxLogic logic)
{
    /// <summary>拿信：把存在 Cloudflare 的信收進收信人的收件匣</summary>
    public Task<Round> ReceiveMailListAsync(CancellationToken stoppingToken) => logic.ReceiveMailListAsync(stoppingToken);
}

using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信：把入口的叫醒交給 InboxLogic，結果原樣交回</summary>
public class InboxService(InboxLogic logic)
{
    /// <summary>把存在 Cloudflare 的信拿回來，寫進收信人 WebMail 的收件匣</summary>
    /// <param name="stoppingToken">程式結束</param>
    public Task<Round> ReceiveMailListAsync(CancellationToken stoppingToken) => logic.ReceiveMailListAsync(stoppingToken);
}

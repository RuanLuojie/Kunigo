namespace Kunigo.MailJob.Mail;

/// <summary>寄信：把入口的叫醒交給 MailLogic，結果原樣交回</summary>
public class MailService(MailLogic logic)
{
    /// <summary>把排著的信寄出去</summary>
    /// <param name="stoppingToken">程式結束</param>
    /// <returns>這一輪寄出幾封</returns>
    public Task<int> SendQueuedAsync(CancellationToken stoppingToken) => logic.SendQueuedAsync(stoppingToken);
}

namespace Kunigo.MailJob.Mail;

/// <summary>寄信：把入口的叫醒交給 MailLogic</summary>
public class MailService(MailLogic logic)
{
    /// <summary>換新 Resend 的權杖：該換新的授權跟 Resend 換新</summary>
    public Task<int> RenewAsync(CancellationToken stoppingToken) => logic.RenewAsync(stoppingToken);

    /// <summary>寄出排著的信：把排著的信寄出去</summary>
    public Task<int> SendQueuedAsync(CancellationToken stoppingToken) => logic.SendQueuedAsync(stoppingToken);
}

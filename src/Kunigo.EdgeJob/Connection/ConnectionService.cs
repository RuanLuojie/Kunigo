using Kunigo.Job;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare 的授權：把入口的叫醒交給 ConnectionLogic</summary>
public class ConnectionService(ConnectionLogic logic)
{
    /// <summary>換新權杖：快到期的換一把新的</summary>
    public Task<Round> RenewAsync(CancellationToken stoppingToken) => logic.RenewAsync(stoppingToken);
}

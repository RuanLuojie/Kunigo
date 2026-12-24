using Kunigo.Job;

namespace Kunigo.EdgeJob.Firewall;

/// <summary>防火牆：把入口的叫醒交給 FirewallLogic</summary>
public class FirewallService(FirewallLogic logic)
{
    /// <summary>放上去：把該放的放上 Cloudflare</summary>
    public Task<Round> PlaceAsync(CancellationToken stoppingToken) => logic.PlaceAsync(stoppingToken);
}

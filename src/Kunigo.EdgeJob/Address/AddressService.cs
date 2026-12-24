using Kunigo.Job;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱轉寄：把入口的叫醒交給 AddressLogic</summary>
public class AddressService(AddressLogic logic)
{
    /// <summary>交給 Cloudflare：把要送的每一筆放上 Cloudflare</summary>
    public Task<Round> SendAddressListAsync(CancellationToken stoppingToken) => logic.SendAddressListAsync(stoppingToken);
}

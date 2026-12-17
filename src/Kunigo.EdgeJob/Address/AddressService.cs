using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱轉寄：把入口的叫醒交給 AddressLogic，結果原樣交回</summary>
public class AddressService(AddressLogic logic)
{
    /// <summary>把要送的每一筆交給 Cloudflare</summary>
    /// <param name="stoppingToken">程式結束</param>
    public Task<Round> SendAddressListAsync(CancellationToken stoppingToken) => logic.SendAddressListAsync(stoppingToken);
}

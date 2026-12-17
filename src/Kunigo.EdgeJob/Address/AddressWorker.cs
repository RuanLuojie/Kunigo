using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱轉寄的入口：person 庫（辦好、停用、刪除）或 access 庫（登入成功）送 account_queued 就醒，沒通知也每 60 秒醒一次</summary>
public class AddressWorker(IServiceScopeFactory scopes, Databases databases, RoundWorker.RoundSettings settings, ILogger<AddressWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>這一塊的名字</summary>
    protected override string Name => "公司信箱轉寄";

    /// <summary>聽 person 庫和 access 庫的 account_queued</summary>
    protected override IEnumerable<(string ConnectionString, string Channel)> Channels =>
        [(databases.Listening(Databases.Person), "account_queued"), (databases.Listening(Databases.Access), "account_queued")];

    /// <summary>送一輪</summary>
    /// <param name="services">這一輪的 DI 範圍</param>
    /// <param name="woken">是不是被通知叫醒</param>
    /// <param name="stoppingToken">程式結束</param>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<AddressService>().SendAddressListAsync(stoppingToken);
}

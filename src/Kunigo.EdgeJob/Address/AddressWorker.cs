using Kunigo.Database;
using Kunigo.EdgeJob.Core;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Address;

/// <summary>公司信箱轉寄的入口：人員辦好、停用、刪除或登入成功時醒來，把轉寄放上 Cloudflare</summary>
public class AddressWorker(IServiceScopeFactory scopes, DatabaseSettings database, RoundWorker.RoundSettings settings, ILogger<AddressWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected override string Name => "公司信箱轉寄";

    /// <summary>要聽的通知：account_queued</summary>
    protected override IEnumerable<NoticeSource> Channels =>
        [new NoticeSource { connection_string = database.Listening("shared"), account_sql = AccountConnection.Sql, channel = "account_queued" }];

    /// <summary>送一輪：把要送的收信位址交給 Cloudflare</summary>
    protected override Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken) =>
        services.GetRequiredService<AddressService>().SendAddressListAsync(stoppingToken);
}

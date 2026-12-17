using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Block;

/// <summary>黑名單同步的入口：event 庫的黑名單變了（block_changed）就同步；名單上下一筆到期時再同步一次</summary>
/// <remarks>
/// 同步是整份換掉，不是有待辦才做，所以只在該做的時候做：收到通知（監聽連上、重連時也算一次，沒連上那段時間可能變過）、到了下一筆到期的時刻、上一次沒做成或還沒設定 Cloudflare。
/// 其他時候每 60 秒醒來只看一下要不要做。
/// </remarks>
public class BlockWorker(IServiceScopeFactory scopes, Databases databases, RoundWorker.RoundSettings settings, ILogger<BlockWorker> logger)
    : RoundWorker(scopes, settings, logger)
{
    /// <summary>還要再同步一次：上一次沒做成或還沒設定 Cloudflare（啟動時由監聽連上的那一次叫醒，不另外算）</summary>
    private bool pending;

    /// <summary>名單上下一筆到期的時刻；到了就再同步一次</summary>
    private DateTime? wakeAt;

    /// <summary>這一塊的名字</summary>
    protected override string Name => "黑名單同步";

    /// <summary>聽 event 庫的 block_changed</summary>
    protected override IEnumerable<(string ConnectionString, string Channel)> Channels =>
        [(databases.Listening(Databases.Event), "block_changed")];

    /// <summary>該同步就同步一次</summary>
    /// <param name="services">這一輪的 DI 範圍</param>
    /// <param name="woken">是不是被通知叫醒</param>
    /// <param name="stoppingToken">程式結束</param>
    protected override async Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken)
    {
        if (!(pending || woken || wakeAt <= DateTime.UtcNow))
        {
            return new Round { wake_at = wakeAt };
        }

        // 先記成還要再做：這一次丟出錯誤時，下一輪重做
        pending = true;
        var round = await services.GetRequiredService<BlockService>().SyncAsync(stoppingToken);
        pending = !round.configured;
        wakeAt = round.wake_at;

        return round;
    }
}

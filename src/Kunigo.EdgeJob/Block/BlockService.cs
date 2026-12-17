using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Block;

/// <summary>黑名單同步：把入口的叫醒交給 BlockLogic，結果原樣交回</summary>
public class BlockService(BlockLogic logic)
{
    /// <summary>同步黑名單到 Cloudflare</summary>
    /// <param name="stoppingToken">程式結束</param>
    public Task<Round> SyncAsync(CancellationToken stoppingToken) => logic.SyncAsync(stoppingToken);
}

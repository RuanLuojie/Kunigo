namespace Kunigo.Job;

/// <summary>每一塊的入口：讓每一塊有事時被通知叫醒、沒事也定時醒來做一輪</summary>
public abstract class RoundWorker(IServiceScopeFactory scopes, RoundWorker.RoundSettings settings, ILogger logger) : BackgroundService
{
    /// <summary>名字：記錄裡寫的這一塊的名稱</summary>
    protected abstract string Name { get; }

    /// <summary>要聽的通知：這一塊要聽的庫和通道</summary>
    protected abstract IEnumerable<NoticeSource> Channels { get; }

    /// <summary>做一輪：這一塊醒來要做的事</summary>
    protected abstract Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken);

    /// <summary>一輪一輪做：從啟動做到程式結束</summary>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await Task.Yield();

        var listener = new Listener(logger);
        listener.Start(Channels, stoppingToken);

        var woken = false;
        bool? configured = null;

        while (!stoppingToken.IsCancellationRequested)
        {
            DateTime? wakeAt = null;

            try
            {
                using var scope = scopes.CreateScope();
                var round = await RunAsync(scope.ServiceProvider, woken, stoppingToken);
                wakeAt = round.wake_at;

                if (!round.configured && configured != false)
                {
                    logger.LogInformation("{Name}：{Missing} 還沒連接、停用或要重新連接，這一塊不做", Name, round.missing);
                }
                else if (round.configured && configured == false)
                {
                    logger.LogInformation("{Name}：可以做了，開始", Name);
                }

                configured = round.configured;
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(error, "{Name}：這一輪失敗，等下一次通知或 {Seconds} 秒後重來", Name, settings.Seconds);
            }

            var most = TimeSpan.FromSeconds(settings.Seconds);
            if (wakeAt is { } at && at - DateTime.UtcNow < most)
            {
                most = at - DateTime.UtcNow;
            }

            woken = await listener.WaitAsync(most, stoppingToken);
        }
    }

    #region 模型

    /// <summary>醒來的間隔：每一塊多久自己醒一次</summary>
    public class RoundSettings
    {
        /// <summary>秒數：沒收到通知時隔幾秒自己醒</summary>
        public int Seconds { get; set; } = 60;
    }

    #endregion
}

namespace Kunigo.MailJob.Core;

/// <summary>每一塊的入口：有事寫進來就被資料庫的通知叫醒，沒收到通知也每 60 秒自己醒一次，醒了就做一輪</summary>
/// <remarks>
/// 一輪在一個新的 DI 範圍裡做（DbContext 一輪一個）。這一輪出錯只記下來，等下一次通知或 60 秒後重來；程式停了，事情照樣排在資料庫，程式回來就接著做。
/// 這一站沒設定那一塊要的外面服務時，只在「有設定 → 沒設定」變化的那一次記一行，之後安靜地每 60 秒再看一次設定。
/// </remarks>
public abstract class RoundWorker(IServiceScopeFactory scopes, RoundWorker.RoundSettings settings, ILogger logger) : BackgroundService
{
    /// <summary>這一塊的名字，記錄用</summary>
    protected abstract string Name { get; }

    /// <summary>這一塊要聽的通知：每一個（監聽用的連線字串、通道名稱）；不聽通知的（例：每天定時的）回空的</summary>
    protected abstract IEnumerable<(string ConnectionString, string Channel)> Channels { get; }

    /// <summary>做一輪</summary>
    /// <param name="services">這一輪的 DI 範圍</param>
    /// <param name="woken">這一次是不是被通知叫醒（連上監聽時也算一次）</param>
    /// <param name="stoppingToken">程式結束</param>
    protected abstract Task<Round> RunAsync(IServiceProvider services, bool woken, CancellationToken stoppingToken);

    /// <summary>監聽通知、一輪一輪做，直到程式結束</summary>
    /// <param name="stoppingToken">程式結束</param>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // 讓出執行緒：第一輪不擋住其他塊啟動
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
                    logger.LogInformation("{Name}：這一站沒有設定 {Missing}（connection.connection 沒有那一列或停用），這一塊不做", Name, round.missing);
                }
                else if (round.configured && configured == false)
                {
                    logger.LogInformation("{Name}：設定好了，開始做", Name);
                }

                configured = round.configured;
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(error, "{Name}：這一輪失敗，等下一次通知或 {Seconds} 秒後重來", Name, settings.Seconds);
            }

            // 等下一次通知，最多等到平常的間隔，或這一塊要的時刻（早的那一個）
            var most = TimeSpan.FromSeconds(settings.Seconds);
            if (wakeAt is { } at && at - DateTime.UtcNow < most)
            {
                most = at - DateTime.UtcNow;
            }

            woken = await listener.WaitAsync(most, stoppingToken);
        }
    }

    #region 模型

    /// <summary>每一塊多久自己醒一次（Round）</summary>
    public class RoundSettings
    {
        /// <summary>沒收到通知時，隔幾秒自己查一次</summary>
        public int Seconds { get; set; } = 60;
    }

    #endregion
}

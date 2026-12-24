using Kunigo.Areas.Saas.Service;

namespace Kunigo.Areas.Saas.Core;

/// <summary>即時更新的監聽：站台開著就一直聽訊息的變動，交給開著通訊的人</summary>
public class MessengerListener(IServiceScopeFactory scopes, ILogger<MessengerListener> logger) : BackgroundService
{
    /// <summary>聽通知：斷線時記下來、5 秒後重接，直到站台關閉</summary>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = scopes.CreateScope();
                await scope.ServiceProvider.GetRequiredService<MessengerService>().LoadListen(stoppingToken);
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(error, "通訊的即時更新斷線，5 秒後重接");
                await Task.Delay(TimeSpan.FromSeconds(5), stoppingToken);
            }
        }
    }
}

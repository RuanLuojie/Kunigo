using System.Threading.Channels;
using Npgsql;

namespace Kunigo.EdgeJob.Core;

/// <summary>叫醒一塊：監聽資料庫送來的通知；一塊可以聽好幾個庫的好幾個通道</summary>
/// <remarks>
/// 一個通道一條獨立、不進連線池的連線。LISTEN/NOTIFY 只在同一個庫裡有效，所以要聽送通知的那一庫。
/// 連上（或斷線後重連）時先叫醒一次：沒連上的那段時間送的通知收不到，醒來查一輪就補上。
/// 連不上只記下來，60 秒後重連；這段時間那一塊照樣每 60 秒自己查一次。
/// </remarks>
public sealed class Listener(ILogger logger)
{
    /// <summary>收到的通知：最多留一則，連續好幾則只算叫醒一次</summary>
    private readonly Channel<bool> signal = Channel.CreateBounded<bool>(new BoundedChannelOptions(1) { FullMode = BoundedChannelFullMode.DropWrite });

    /// <summary>開始監聽：每一個（庫、通道）各開一條連線，在背景一直聽到程式結束</summary>
    /// <param name="sources">要聽的每一個（監聽用的連線字串、通道名稱）</param>
    /// <param name="stoppingToken">程式結束</param>
    public void Start(IEnumerable<(string ConnectionString, string Channel)> sources, CancellationToken stoppingToken)
    {
        foreach (var source in sources)
        {
            _ = Task.Run(async () =>
            {
                while (!stoppingToken.IsCancellationRequested)
                {
                    try
                    {
                        await using var connection = new NpgsqlConnection(source.ConnectionString);
                        connection.Notification += (_, _) => signal.Writer.TryWrite(true);
                        await connection.OpenAsync(stoppingToken);

                        // 通道名稱是程式裡的常數，不是外面送來的字
                        await using (var command = new NpgsqlCommand($"{AccountConnection.Sql}; LISTEN {source.Channel}", connection))
                        {
                            await command.ExecuteNonQueryAsync(stoppingToken);
                        }

                        // 連上時先叫醒一次，補上沒連上那段時間的通知
                        signal.Writer.TryWrite(true);

                        while (!stoppingToken.IsCancellationRequested)
                        {
                            await connection.WaitAsync(stoppingToken);
                        }
                    }
                    catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
                    {
                        return;
                    }
                    catch (Exception error)
                    {
                        logger.LogWarning(error, "監聽通知 {Channel} 斷了，60 秒後重連", source.Channel);

                        try
                        {
                            await Task.Delay(TimeSpan.FromSeconds(60), stoppingToken);
                        }
                        catch (OperationCanceledException)
                        {
                            return;
                        }
                    }
                }
            }, stoppingToken);
        }
    }

    /// <summary>等下一則通知，最多等到時限；回 true 是被通知叫醒，false 是時間到</summary>
    /// <param name="most">最多等多久</param>
    /// <param name="stoppingToken">程式結束</param>
    public async Task<bool> WaitAsync(TimeSpan most, CancellationToken stoppingToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
        timeout.CancelAfter(most < TimeSpan.Zero ? TimeSpan.Zero : most);

        var woken = false;

        try
        {
            woken = await signal.Reader.ReadAsync(timeout.Token);
        }
        catch (OperationCanceledException) when (!stoppingToken.IsCancellationRequested)
        {
        }

        // 等的這段時間又來的通知併成這一次
        while (signal.Reader.TryRead(out _))
        {
            woken = true;
        }

        return woken;
    }
}

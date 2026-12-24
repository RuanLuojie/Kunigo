using System.Threading.Channels;
using Npgsql;

namespace Kunigo.Job;

/// <summary>叫醒一塊：讓每一塊收到資料庫的通知就醒來</summary>
public sealed class Listener(ILogger logger)
{
    /// <summary>收到的通知：連續好幾則只算叫醒一次</summary>
    private readonly Channel<bool> signal = Channel.CreateBounded<bool>(new BoundedChannelOptions(1) { FullMode = BoundedChannelFullMode.DropWrite });

    /// <summary>開始監聽：每一個要聽的通知各開一條連線，聽到程式結束</summary>
    public void Start(IEnumerable<NoticeSource> sources, CancellationToken stoppingToken)
    {
        foreach (var source in sources)
        {
            _ = Task.Run(async () =>
            {
                while (!stoppingToken.IsCancellationRequested)
                {
                    try
                    {
                        await using var connection = new NpgsqlConnection(source.connection_string);
                        connection.Notification += (_, _) => signal.Writer.TryWrite(true);
                        await connection.OpenAsync(stoppingToken);

                        await using (var command = new NpgsqlCommand($"{source.account_sql}; LISTEN {source.channel}", connection))
                        {
                            await command.ExecuteNonQueryAsync(stoppingToken);
                        }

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
                        logger.LogWarning(error, "監聽通知 {Channel} 斷了，60 秒後重連", source.channel);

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

    /// <summary>等通知：等到下一則通知或時限</summary>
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

        while (signal.Reader.TryRead(out _))
        {
            woken = true;
        }

        return woken;
    }
}

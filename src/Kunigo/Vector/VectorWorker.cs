using Npgsql;

namespace Kunigo.Vector;

/// <summary>背景補向量：站台啟動和收到通知時補向量</summary>
public class VectorWorker(IServiceScopeFactory scopes, VectorWorker.VectorSettings settings, ILogger<VectorWorker> logger) : BackgroundService
{
    /// <summary>監聽通知：每收到一次通知補一輪</summary>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await using var listen = new NpgsqlConnection(settings.ListenConnectionString);
                await listen.OpenAsync(stoppingToken);
                await using (var command = new NpgsqlCommand("LISTEN embedding_queued", listen))
                {
                    await command.ExecuteNonQueryAsync(stoppingToken);
                }

                while (!stoppingToken.IsCancellationRequested)
                {
                    using (var scope = scopes.CreateScope())
                    {
                        scope.ServiceProvider.GetRequiredService<VectorService>().LoadEmbedded();
                    }

                    await listen.WaitAsync(TimeSpan.FromSeconds(60), stoppingToken);
                }
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(error, "向量補轉失敗，60 秒後重來");
                await Task.Delay(TimeSpan.FromSeconds(60), stoppingToken);
            }
        }
    }

    #region 模型

    /// <summary>向量設定：模型放哪、用哪一版、聽通知的連線</summary>
    public class VectorSettings
    {
        /// <summary>模型資料夾：從內容根目錄算起</summary>
        public string ModelPath { get; set; } = "Vector";

        /// <summary>模型名稱：換模型時改這裡，存著的向量會在背景重轉</summary>
        public string Model { get; set; } = "onnx-community/embeddinggemma-300m-ONNX@5090578d model_quantized";

        /// <summary>監聽連線：聽 embedding_queued 通知的 kunigo 庫連線</summary>
        public string ListenConnectionString { get; set; } = string.Empty;
    }

    #endregion
}

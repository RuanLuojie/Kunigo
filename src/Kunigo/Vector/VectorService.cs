using Models.Vector;
using Npgsql;

namespace Kunigo.Vector;

/// <summary>背景補向量：站台啟動時補一輪，之後收到來源庫的通知就補一輪</summary>
/// <remarks>來源表有變動時，來源庫在 embedding_queued 通道發通知；沒有通知也每 60 秒補一輪（與寄信佇列相同）。
/// 連不上資料庫或轉失敗只記下來，60 秒後重來；記帳與其他功能照常，沒有向量的列照原本的方式顯示。</remarks>
public class VectorService(IServiceScopeFactory scopes, VectorEncoder encoder, VectorService.VectorSettings settings, ILogger<VectorService> logger) : BackgroundService
{
    /// <summary>監聽通知，補上待轉的向量</summary>
    /// <param name="stoppingToken">站台關閉</param>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                // 監聽來源庫的通知：獨立一條連線，不佔站台的連線池
                await using var listen = new NpgsqlConnection(settings.ListenConnectionString);
                await listen.OpenAsync(stoppingToken);
                await using (var command = new NpgsqlCommand("LISTEN embedding_queued", listen))
                {
                    await command.ExecuteNonQueryAsync(stoppingToken);
                }

                while (!stoppingToken.IsCancellationRequested)
                {
                    // 補一輪：待轉的列一列一列轉成向量寫回，寫一列存一列
                    using (var scope = scopes.CreateScope())
                    {
                        var store = scope.ServiceProvider.GetRequiredService<VectorStore>();
                        store.QueryEmbeddingSourceList(encoder.Model).ForEach(row => store.InsertEmbeddingList([new embedding
                        {
                            id = row.embedding_id ?? 0,
                            source_db = row.source_db!,
                            source_table = row.source_table!,
                            source_id = row.source_id!.Value,
                            purpose = row.purpose!,
                            text = row.text!,
                            model = encoder.Model,
                            vector = encoder.Encode(row.purpose!, row.text!),
                        }]));
                    }

                    // 等下一次通知，最多 60 秒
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

    /// <summary>向量設定（Vector）</summary>
    public class VectorSettings
    {
        /// <summary>模型檔所在的資料夾，從內容根目錄算起</summary>
        public string ModelPath { get; set; } = string.Empty;

        /// <summary>模型名稱與版本，寫進 embedding.model；換模型時改這裡，存著的向量會在背景重轉</summary>
        public string Model { get; set; } = string.Empty;

        /// <summary>監聽 embedding_queued 通知的連線：vector 庫（連線字串 Vector），不進連線池</summary>
        public string ListenConnectionString { get; set; } = string.Empty;
    }

    #endregion
}

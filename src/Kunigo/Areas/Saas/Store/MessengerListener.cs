using System.Collections.Concurrent;
using System.Threading.Channels;
using Npgsql;

namespace Kunigo.Areas.Saas.Store;

/// <summary>通訊的即時更新：聽 service 庫的 message_changed，把有變動的對話交給開著通訊、看得到它的那幾位</summary>
/// <remarks>資料庫在 message 多一列、少一列時發通知，內容是「群組編號|看得到的人」；一位開著通訊的人一條管道，收到的是對話的代號（p 加帳號編號、g 加群組編號）。
/// 連線斷了 5 秒後重接；接上（含重接）時每一條管道都收到「*」，斷線期間漏掉的由畫面整個重查。</remarks>
public class MessengerListener(MessengerListener.ListenSettings settings, ILogger<MessengerListener> logger) : BackgroundService
{
    /// <summary>開著通訊的每一條管道：管道對到那一位的帳號編號</summary>
    private readonly ConcurrentDictionary<Channel<string>, int> watchers = new();

    /// <summary>開一條管道：登入那一位看得到的對話有變動時收到那個對話的代號</summary>
    /// <param name="accountId">登入的帳號編號</param>
    public Channel<string> Join(int accountId)
    {
        var channel = Channel.CreateBounded<string>(new BoundedChannelOptions(100) { FullMode = BoundedChannelFullMode.DropOldest });
        watchers[channel] = accountId;
        return channel;
    }

    /// <summary>收掉一條管道：畫面關了、斷線了</summary>
    /// <param name="channel">Join 開的那一條</param>
    public void Leave(Channel<string> channel) => watchers.TryRemove(channel, out _);

    /// <summary>聽通知：連上就一直等，斷了 5 秒後重接</summary>
    /// <param name="stoppingToken">站台關閉</param>
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                // 監聽 service 庫的通知：獨立一條連線，不佔站台的連線池
                await using var listen = new NpgsqlConnection(settings.ListenConnectionString);
                await listen.OpenAsync(stoppingToken);
                listen.Notification += (_, note) => Tell(note.Payload);
                await using (var command = new NpgsqlCommand("LISTEN message_changed", listen))
                {
                    await command.ExecuteNonQueryAsync(stoppingToken);
                }

                // 接上了：沒接上的那段時間可能漏掉通知，每一位都整個重查一次
                Tell("*");

                while (!stoppingToken.IsCancellationRequested)
                {
                    await listen.WaitAsync(stoppingToken);
                }
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(error, "通訊的即時更新斷線，5 秒後重接");
                await Task.Delay(TimeSpan.FromSeconds(5), stoppingToken);
            }
        }
    }

    /// <summary>把一則通知交給看得到的那幾位：群組是 g 加群組編號，跟一個人的對話是 p 加對方的帳號編號（跟自己的是自己的）</summary>
    /// <param name="payload">「群組編號|看得到的人」，或「*」（每一位都重查）</param>
    private void Tell(string payload)
    {
        var parts = payload.Split('|');
        var group = parts[0];
        var members = parts.Skip(1).SelectMany(one => one.Split(',', StringSplitOptions.RemoveEmptyEntries)).Select(one => int.TryParse(one, out var id) ? id : 0).ToList();

        watchers.Where(one => payload == "*" || members.Contains(one.Value)).ToList().ForEach(one => one.Key.Writer.TryWrite(
            payload == "*" ? "*" : group != string.Empty ? "g" + group : "p" + members.Where(id => id != one.Value).DefaultIfEmpty(one.Value).First()));
    }

    #region 模型

    /// <summary>監聽的設定</summary>
    public class ListenSettings
    {
        /// <summary>監聽 message_changed 的連線：service 庫，不進連線池</summary>
        public string ListenConnectionString { get; set; } = string.Empty;
    }

    #endregion
}

using System.Collections.Concurrent;
using System.Threading.Channels;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>即時更新管道：記著開著通訊的每一位，讓有變動的對話送得到他的畫面</summary>
public class MessengerHub
{
    /// <summary>管道表：每一條管道是哪一位的</summary>
    private readonly ConcurrentDictionary<Channel<string>, int> watchers = new();

    /// <summary>開著的管道：讓聽到通知時找得到要送給誰</summary>
    public IEnumerable<KeyValuePair<Channel<string>, int>> Watchers => watchers;

    /// <summary>開管道：讓開著通訊的人收到他看得到的對話的變動</summary>
    public Channel<string> Join(int accountId)
    {
        var channel = Channel.CreateBounded<string>(new BoundedChannelOptions(100) { FullMode = BoundedChannelFullMode.DropOldest });
        watchers[channel] = accountId;
        return channel;
    }

    /// <summary>收管道：畫面關了、斷線時不再送給他</summary>
    public void Leave(Channel<string> channel) => watchers.TryRemove(channel, out _);
}

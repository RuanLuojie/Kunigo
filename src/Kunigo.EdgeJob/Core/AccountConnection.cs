using System.Data.Common;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;
using Kunigo.EdgeJob.Inbox;

namespace Kunigo.EdgeJob.Core;

/// <summary>每一次開連線都把連線設定 app.account_id 寫成空字串、app.script 寫成這支程式帶的收信程式的版本</summary>
/// <remarks>app.account_id：每張表的 Row-Level Security 照它決定看得到哪幾列；公司信箱轉寄是背景工作，沒有登入的人，只看得到 account_id 是空的列。
/// app.script：vw_address 照它知道這一版收信程式放上 Cloudflare 了沒。連線池會重用連線，所以每次開都重寫。</remarks>
public sealed class AccountConnection : DbConnectionInterceptor
{
    /// <summary>寫入 app.account_id、app.script 的那一句；監聽通知的連線（Listener）開好時也跑這一句</summary>
    public static readonly string Sql = $"SELECT set_config('app.account_id', '', false), set_config('app.script', '{Script.Version}', false)";

    /// <summary>開好連線（同步）：寫入空的帳號編號</summary>
    /// <param name="connection">剛開好的連線</param>
    /// <param name="eventData">開連線的事件資料</param>
    public override void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
    {
        using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        command.ExecuteNonQuery();
    }

    /// <summary>開好連線（非同步）：寫入空的帳號編號</summary>
    /// <param name="connection">剛開好的連線</param>
    /// <param name="eventData">開連線的事件資料</param>
    /// <param name="cancellationToken">取消</param>
    public override async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
    {
        await using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }
}

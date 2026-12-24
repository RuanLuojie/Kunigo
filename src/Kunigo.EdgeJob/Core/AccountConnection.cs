using System.Data.Common;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;
using Kunigo.EdgeJob.Inbox;

namespace Kunigo.EdgeJob.Core;

/// <summary>連線設定：讓每張表的 Row-Level Security 照空的帳號編號放行，vw_address 知道這一版收信程式放上去了沒</summary>
public sealed class AccountConnection : DbConnectionInterceptor
{
    /// <summary>設定的那一句：寫入 app.account_id、app.script，監聽通知的連線也用</summary>
    public static readonly string Sql = $"SELECT set_config('app.account_id', '', false), set_config('app.script', '{Script.Version}', false)";

    /// <summary>開好連線：寫入連線設定</summary>
    public override void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
    {
        using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        command.ExecuteNonQuery();
    }

    /// <summary>開好連線：寫入連線設定</summary>
    public override async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
    {
        await using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }
}

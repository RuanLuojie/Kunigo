using System.Data.Common;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;

namespace Kunigo.MailJob.Core;

/// <summary>連線設定：讓寄信程式讀寫每個人在 WebMail 寫的信，其他表只看得到不屬於任何人的列</summary>
public sealed class AccountConnection : DbConnectionInterceptor
{
    /// <summary>設定的那一句：寫入 app.account_id、app.role，監聽通知的連線也用</summary>
    public const string Sql = "SELECT set_config('app.account_id', '', false), set_config('app.role', 'mailjob', false)";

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

using System.Data.Common;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;

namespace Kunigo.MailJob.Core;

/// <summary>每一次開連線都把連線設定 app.account_id 寫成空字串、app.role 寫成 mailjob：每張表的 Row-Level Security 照它們決定看得到哪幾列</summary>
/// <remarks>寄信是背景工作，沒有登入的人；mail 表給 mailjob 這個角色讀寫整張表，每一個人在 WebMail 寫的信才寄得出去，其他表只看得到 account_id 是空的列。
/// 連線池會重用連線，所以每次開都重寫。</remarks>
public sealed class AccountConnection : DbConnectionInterceptor
{
    /// <summary>寫入 app.account_id、app.role 的那一句；監聽通知的連線（Listener）開好時也跑這一句</summary>
    public const string Sql = "SELECT set_config('app.account_id', '', false), set_config('app.role', 'mailjob', false)";

    /// <summary>開好連線（同步）：寫入空的帳號編號和角色</summary>
    /// <param name="connection">剛開好的連線</param>
    /// <param name="eventData">開連線的事件資料</param>
    public override void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
    {
        using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        command.ExecuteNonQuery();
    }

    /// <summary>開好連線（非同步）：寫入空的帳號編號和角色</summary>
    /// <param name="connection">剛開好的連線</param>
    /// <param name="eventData">開連線的事件資料</param>
    /// <param name="cancellationToken">取消</param>
    public override async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
    {
        await using var command = new NpgsqlCommand(Sql, (NpgsqlConnection)connection);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }
}

using Microsoft.Extensions.DependencyInjection;
using Models.Edge;
using Npgsql;
using NpgsqlTypes;
using Kunigo.EdgeJob.Core;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信的資料存取：edge 庫的 vw_inbox（信會進 WebMail 的公司信箱和它是誰的），收到的信交給 mail 庫的 mail.receive 收下</summary>
public class InboxStore(EdgeDbContext db, [FromKeyedServices(Databases.Mail)] NpgsqlDataSource mail)
{
    #region 統一的查詢來源

    /// <summary>信會進 WebMail 的每一個公司信箱和它是誰的</summary>
    private IQueryable<vw_inbox> ValidRows => db.vw_inboxes;

    #endregion

    #region 專用查詢方法

    /// <summary>信會進 WebMail 的每一個公司信箱和它是誰的</summary>
    public List<vw_inbox> QueryInboxItems() => [.. ValidRows];

    /// <summary>一個公司信箱是誰的；信不會進 WebMail 的是空的</summary>
    /// <param name="email">公司信箱，全小寫</param>
    public vw_inbox? QueryInboxItem(string email) =>
        ValidRows.FirstOrDefault(row => row.email == email);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>收到的信交給 mail 庫收下：一封呼叫一次 mail.receive，同一封信再送一次不會多一封</summary>
    /// <param name="rows">收到的每一封信</param>
    public void InsertMailList(IReadOnlyList<Letter> rows)
    {
        foreach (var row in rows)
        {
            using var command = mail.CreateCommand("SELECT mail.receive($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)");
            command.Parameters.Add(new() { Value = row.letter_id });
            command.Parameters.Add(new() { Value = row.owner_id });
            command.Parameters.Add(new() { Value = row.received_at, NpgsqlDbType = NpgsqlDbType.TimestampTz });
            command.Parameters.Add(new() { Value = row.sender });
            command.Parameters.Add(new() { Value = row.recipients, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text });
            command.Parameters.Add(new() { Value = (object?)row.cc ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text });
            command.Parameters.Add(new() { Value = (object?)row.reply_to ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text });
            command.Parameters.Add(new() { Value = row.subject });
            command.Parameters.Add(new() { Value = row.body });
            command.Parameters.Add(new() { Value = (object?)row.html ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Text });
            command.Parameters.Add(new() { Value = row.files, NpgsqlDbType = NpgsqlDbType.Jsonb });
            command.ExecuteNonQuery();
        }
    }

    #endregion
}

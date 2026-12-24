using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Npgsql;
using NpgsqlTypes;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>公司信箱收信資料存取：讀 vw_address 的 inbox 列，收到的信交給 mail.receive 收下</summary>
public class InboxStore(SharedDbContext db)
{
    #region 統一的查詢來源

    /// <summary>查詢來源：信會進 WebMail 的每一個公司信箱</summary>
    private IQueryable<vw_address> ValidRows => db.vw_addresses.Where(row => row.type == "inbox");

    #endregion

    #region 專用查詢方法

    /// <summary>收信的公司信箱：列出信會進 WebMail 的每一個和它是誰的</summary>
    public List<vw_address> QueryInboxItems() => [.. ValidRows];

    /// <summary>收信的公司信箱：拿出一個公司信箱是誰的</summary>
    public vw_address? QueryInboxItem(string email) =>
        ValidRows.FirstOrDefault(row => row.email == email);

    #endregion

    #region 基本 CRUD 操作

    /// <summary>收下信：把收到的每一封交給 mail.receive</summary>
    public void InsertMailList(IReadOnlyList<Letter> rows)
    {
        foreach (var row in rows)
        {
            db.Database.ExecuteSqlRaw("SELECT mail.receive({0}, {1}, {2}, {3}, {4}, {5}, {6}, {7}, {8}, {9}, {10}, {11})",
                new NpgsqlParameter { Value = row.letter_id },
                new NpgsqlParameter { Value = row.owner_id },
                new NpgsqlParameter { Value = row.received_at, NpgsqlDbType = NpgsqlDbType.TimestampTz },
                new NpgsqlParameter { Value = row.sender },
                new NpgsqlParameter { Value = row.recipients, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text },
                new NpgsqlParameter { Value = (object?)row.cc ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text },
                new NpgsqlParameter { Value = (object?)row.reply_to ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Array | NpgsqlDbType.Text },
                new NpgsqlParameter { Value = row.subject },
                new NpgsqlParameter { Value = row.body },
                new NpgsqlParameter { Value = (object?)row.html ?? DBNull.Value, NpgsqlDbType = NpgsqlDbType.Text },
                new NpgsqlParameter { Value = row.files, NpgsqlDbType = NpgsqlDbType.Jsonb },
                new NpgsqlParameter { Value = row.headers, NpgsqlDbType = NpgsqlDbType.Jsonb });
        }
    }

    #endregion
}

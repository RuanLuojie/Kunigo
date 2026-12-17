using System.Net;
using Microsoft.EntityFrameworkCore;
using Models.Access;

namespace Kunigo.Security.Ticket;

/// <summary>認人唯一碰資料庫的型別</summary>
/// <remarks>只讀 vw_access 的 ticket 列；每一次請求現查。</remarks>
public class TicketStore(AccessDbContext db)
{
    #region 統一的查詢來源

    /// <summary>現在算數的每一張票</summary>
    private IQueryable<vw_access> ValidRows =>
        db.vw_accesses.Where(row => row.type == "ticket" && row.active == true);

    #endregion

    #region 專用查詢方法

    /// <summary>單一：票根雜湊對到、這一次的 IP 落在票的網段裡的那一張</summary>
    /// <param name="hash">票根的 SHA-256</param>
    /// <param name="address">這一次請求的 IP</param>
    public List<vw_access> QueryItem(byte[] hash, string address) =>
        [.. ValidRows.Where(row => row.secret_hash == hash && row.network != null && EF.Functions.ContainsOrEqual((NpgsqlTypes.NpgsqlCidr)row.network, IPAddress.Parse(address)))];

    #endregion
}

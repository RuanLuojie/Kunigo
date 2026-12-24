using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Npgsql;
using Kunigo.Job;

namespace Kunigo.EdgeJob.Connection;

/// <summary>Cloudflare 的授權：讓管理員連接一次之後，權杖一直能用</summary>
public class ConnectionLogic(ConnectionStore store, CloudflareClient cloudflare, Turn turn, ILogger<ConnectionLogic> logger)
{
    /// <summary>換新權杖：vw_connection 說該換新的，先寫開始再跟 Cloudflare 換；換到的存起來，被拒絕的記下原因，連不上的過了時限再換</summary>
    public async Task<Round> RenewAsync(CancellationToken stoppingToken)
    {
        using var alone = await turn.AloneAsync(stoppingToken);

        foreach (var one in store.QueryConnectionItems().Where(row => row.refresh_due == true))
        {
            try
            {
                store.InsertConnectionList([new connection { type = "start", connection_id = one.id, attempt = one.attempt, expires_at = DateTime.UtcNow.AddSeconds(60) }]);
            }
            catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
            {
                continue;
            }

            var reply = await cloudflare.RenewAsync(one, stoppingToken);
            var access = string.Concat(reply.json?["access_token"]);
            var refresh = string.Concat(reply.json?["refresh_token"]);
            double.TryParse(string.Concat(reply.json?["expires_in"]), out var seconds);

            if (access != "" && refresh != "")
            {
                try
                {
                    store.InsertConnectionList([
                        new connection
                        {
                            id = one.grant_id!.Value,
                            type = "grant",
                            connection_id = one.id,
                            client_id = one.grant_client_id,
                            scope = reply.json?["scope"]?.GetValue<string>() ?? one.grant_scope,
                            secret_plain = access,
                            refresh_plain = refresh,
                            cf_account_id = one.cf_account_id,
                            cf_account_name = one.cf_account_name,
                            linked_at = one.linked_at,
                            expires_at = DateTime.UtcNow.AddSeconds(seconds),
                        },
                        new connection { type = "result", connection_id = one.id, attempt = one.attempt, outcome = "done" },
                    ]);
                }
                catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.RaiseException })
                {
                    logger.LogInformation("Cloudflare 的權杖換新：換到一半管理員重新連接了，留重新連接的");
                    continue;
                }
            }
            else if (reply.status_code is 400 or 401)
            {
                store.InsertConnectionList([new connection { type = "result", connection_id = one.id, attempt = one.attempt, outcome = "refused", reason = string.Concat(reply.json?["error_description"] ?? reply.json?["error"]) }]);
            }

            logger.LogInformation("Cloudflare 的權杖換新：{Code} {Reason}", reply.status_code, access != "" ? "換好了" : string.Concat(reply.json?["error"]) + reply.error);
        }

        return new Round();
    }
}

using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using Models.Mail;
using Npgsql;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信：資料庫排進來的每一封信，照管理員設的寄件服務寄出去，一封信只寄一次</summary>
public class MailLogic(MailStore store, SmtpStore smtp, ResendStore resend, MailLogic.MailSettings settings, ILogger<MailLogic> logger)
{
    #region 寄信

    /// <summary>把排著的信一封一封寄出去，直到沒有能寄的</summary>
    /// <remarks>
    /// 照寄信的規則：先寫 start 搶下這封信的這一次（寫不進去就是另一支寄信程式拿走了），用 vw_mail 指定的寄件服務寄，再寫 result。
    /// 被拒的信 vw_mail 會自動換下一個寄件服務，所以寄完一遍再看一遍，直到這一遍沒有搶到任何一封。
    /// 交出去之後不知道結果的不寫 result：過了時限由 vw_mail 列成不確定，不自動重寄。
    /// </remarks>
    /// <param name="stoppingToken">程式結束：寄完手上這一封就停</param>
    /// <returns>這一輪寄出幾封</returns>
    public async Task<int> SendQueuedAsync(CancellationToken stoppingToken)
    {
        var sent = 0;
        int taken;

        do
        {
            taken = 0;

            // 排著、有寄件服務可試的信，照寫進來的先後
            foreach (var letter in store.QueryMailItems("queued"))
            {
                if (stoppingToken.IsCancellationRequested)
                {
                    break;
                }

                // 搶下這封信的這一次：同一封信同一次只能有一列 start，寫不進去就是另一支寄信程式拿走了
                try
                {
                    store.InsertMailList([new mail
                    {
                        type = "start",
                        mail_id = letter.id,
                        attempt = letter.attempt,
                        sender_id = letter.sender_id,
                        expires_at = DateTime.UtcNow.AddSeconds(settings.ClaimSeconds),
                    }]);
                }
                catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
                {
                    continue;
                }

                taken++;

                // 用 vw_mail 指定的那一個寄件服務寄
                var sender = store.QuerySenderItem(letter.sender_id!.Value);
                var result = sender?.type switch
                {
                    "smtp" => await smtp.SendAsync(sender, letter),
                    "resend" => await resend.SendAsync(sender, letter),
                    _ => new SendResult { outcome = "rejected", response = new JsonObject { ["error"] = $"寄件服務 {letter.sender_id} 不存在，或種類不是 smtp、resend" }.ToJsonString() },
                };

                // 有結果才寫：收下了，或確定沒寄出（vw_mail 會換下一個寄件服務）
                if (result.outcome is not null)
                {
                    store.InsertMailList([new mail
                    {
                        type = "result",
                        mail_id = letter.id,
                        attempt = letter.attempt,
                        sender_id = letter.sender_id,
                        outcome = result.outcome,
                        status_code = result.status_code,
                        response = result.response,
                    }]);
                }

                sent += result.outcome == "sent" ? 1 : 0;
                logger.LogInformation("信 {Id} 第 {Attempt} 次，寄件服務 {Sender}（{Type}）：{Outcome} {Code} {Response}",
                    letter.id, letter.attempt, letter.sender_id, sender?.type, result.outcome ?? "不知道結果", result.status_code, result.outcome == "sent" ? string.Empty : result.response);
            }
        }
        while (taken > 0 && !stoppingToken.IsCancellationRequested);

        return sent;
    }

    #endregion

    #region 模型

    /// <summary>寄信設定（Mail，啟動時讀一次）</summary>
    public class MailSettings
    {
        /// <summary>Resend 寄信的 API 網址</summary>
        public string ResendUrl { get; set; } = "https://api.resend.com/emails";

        /// <summary>寄一封信最多等幾秒（要比 ClaimSeconds 短）</summary>
        public int SendSeconds { get; set; } = 120;

        /// <summary>start 的時限：寫 start 之後幾秒還沒有 result 就算不確定</summary>
        public int ClaimSeconds { get; set; } = 180;
    }

    #endregion
}

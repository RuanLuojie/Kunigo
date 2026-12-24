using MailKit;
using MailKit.Security;
using MimeKit;

namespace Kunigo.MailJob.Mail;

/// <summary>SMTP：讓寄信連上 SMTP 寄件服務送信、拿附件網址上的檔案</summary>
public class SmtpClient(HttpClient http)
{
    /// <summary>送出：連上 SMTP 主機送一封信</summary>
    public async Task<MailKit.SendResult> SendAsync(string host, int port, SecureSocketOptions security, string? username, string? password, MimeMessage message, ITransferProgress progress, CancellationToken cancellationToken)
    {
        using var client = new MailKit.Net.Smtp.SmtpClient();
        await client.ConnectAsync(host, port, security, cancellationToken);

        if (!string.IsNullOrEmpty(username))
        {
            await client.AuthenticateAsync(username, password ?? string.Empty, cancellationToken);
        }

        var reply = await client.SendAsync(message, cancellationToken, progress);

        try
        {
            await client.DisconnectAsync(true, CancellationToken.None);
        }
        catch (Exception)
        {
        }

        return reply;
    }

    /// <summary>拿檔案：附件網址上的檔案</summary>
    public Task<byte[]> DownloadAsync(string url, CancellationToken cancellationToken) =>
        http.GetByteArrayAsync(url, cancellationToken);
}

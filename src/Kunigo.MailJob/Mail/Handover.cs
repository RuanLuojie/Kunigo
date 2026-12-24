using MailKit;

namespace Kunigo.MailJob.Mail;

/// <summary>交出去了沒：寄 SMTP 時分得出信被拒還是不知道結果</summary>
public sealed class Handover : ITransferProgress
{
    /// <summary>開始了：信的內容已經開始送出</summary>
    public bool started { get; private set; }

    /// <summary>回報進度：MailKit 送出一段時記下開始了</summary>
    public void Report(long bytesTransferred, long totalSize) => started = true;

    /// <summary>回報進度：MailKit 送出一段時記下開始了</summary>
    public void Report(long bytesTransferred) => started = true;
}

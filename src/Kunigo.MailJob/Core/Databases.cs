using Npgsql;

namespace Kunigo.MailJob.Core;

/// <summary>mail 庫的連線字串：設定 ConnectionStrings:Mail，啟動時讀一次</summary>
/// <remarks>用 kunigo 帳號連；Application Name 一律寫成 mailjob（連線字串沒寫也補上），資料庫照它認出是寄信程式。沒設就不啟動，訊息寫明缺哪一條。</remarks>
public sealed class Databases
{
    /// <summary>連線名稱：mail 庫（信、寄件服務）</summary>
    public const string Mail = "Mail";

    /// <summary>整理好的連線字串</summary>
    private readonly string mail;

    /// <summary>從設定讀 mail 庫的連線字串，補上 Application Name</summary>
    /// <param name="configuration">設定</param>
    public Databases(IConfiguration configuration)
    {
        mail = new NpgsqlConnectionStringBuilder(
            configuration.GetConnectionString(Mail) is { Length: > 0 } text
                ? text
                : throw new InvalidOperationException($"沒有設定連線字串 ConnectionStrings:{Mail}（環境變數 ConnectionStrings__{Mail}）"))
        {
            ApplicationName = "mailjob",
        }.ConnectionString;
    }

    /// <summary>mail 庫的連線字串（進連線池，給 DbContext 用）</summary>
    /// <param name="name">連線名稱：Databases.Mail</param>
    public string Pooled(string name) => mail;

    /// <summary>mail 庫監聽通知用的連線字串：獨立一條、不進連線池</summary>
    /// <param name="name">連線名稱：Databases.Mail</param>
    public string Listening(string name) => new NpgsqlConnectionStringBuilder(mail) { Pooling = false }.ConnectionString;
}

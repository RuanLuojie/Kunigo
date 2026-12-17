using Npgsql;

namespace Kunigo.EdgeJob.Core;

/// <summary>連線字串：edge 庫（查、寫），person、access、event 庫（只聽通知），mail 庫（把收到的信交給它收下）；設定 ConnectionStrings:&lt;名稱&gt;，啟動時讀一次</summary>
/// <remarks>用 kunigo 帳號連；Application Name 一律寫成 edgejob（連線字串沒寫也補上），資料庫照它認出是這支程式。少一條就不啟動，訊息寫明缺哪一條。</remarks>
public sealed class Databases
{
    /// <summary>連線名稱：edge 庫（Cloudflare 權杖、要送的、送過的、黑名單）</summary>
    public const string Edge = "Edge";

    /// <summary>連線名稱：person 庫（辦好、停用、刪除時送 account_queued）</summary>
    public const string Person = "Person";

    /// <summary>連線名稱：access 庫（登入成功時送 account_queued）</summary>
    public const string Access = "Access";

    /// <summary>連線名稱：event 庫（黑名單變了送 block_changed）</summary>
    public const string Event = "Event";

    /// <summary>連線名稱：mail 庫（收到的信呼叫 mail.receive 交給它收下）</summary>
    public const string Mail = "Mail";

    /// <summary>整理好的連線字串，照連線名稱</summary>
    private readonly Dictionary<string, string> strings;

    /// <summary>從設定讀五條連線字串，補上 Application Name</summary>
    /// <param name="configuration">設定</param>
    public Databases(IConfiguration configuration)
    {
        strings = new[] { Edge, Person, Access, Event, Mail }.ToDictionary(name => name, name => new NpgsqlConnectionStringBuilder(
            configuration.GetConnectionString(name) is { Length: > 0 } text
                ? text
                : throw new InvalidOperationException($"沒有設定連線字串 ConnectionStrings:{name}（環境變數 ConnectionStrings__{name}）"))
        {
            ApplicationName = "edgejob",
        }.ConnectionString);
    }

    /// <summary>一個庫的連線字串（進連線池，給 DbContext 用）</summary>
    /// <param name="name">連線名稱：Databases.Edge、Databases.Mail</param>
    public string Pooled(string name) => strings[name];

    /// <summary>一個庫監聽通知用的連線字串：獨立一條、不進連線池</summary>
    /// <param name="name">連線名稱：Databases.Person、Databases.Access、Databases.Event</param>
    public string Listening(string name) => new NpgsqlConnectionStringBuilder(strings[name]) { Pooling = false }.ConnectionString;
}

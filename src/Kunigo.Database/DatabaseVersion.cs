using System.Net.Sockets;
using Npgsql;

namespace Kunigo.Database;

/// <summary>資料庫的版本：讓程式只在資料庫連得上、跟自己同一版時做事</summary>
public sealed class DatabaseVersion(DatabaseSettings settings, params string[] databases)
{
    /// <summary>隔多久再看一次</summary>
    private static readonly TimeSpan Gap = TimeSpan.FromSeconds(3);

    /// <summary>程式的版本</summary>
    private static readonly Version Mine = Short(typeof(DatabaseVersion).Assembly.GetName().Version!);

    /// <summary>裝、更新的那一行：這一種電腦要執行的</summary>
    public static readonly string Line = OperatingSystem.IsWindows() ? "powershell -ExecutionPolicy Bypass -File windows.ps1" : "sudo sh linux.sh";

    /// <summary>看一次：能做事是空的，不能就是原因和怎麼辦</summary>
    public async Task<Fault?> QueryFaultAsync(CancellationToken cancellationToken)
    {
        foreach (var database in databases)
        {
            string? written;
            try
            {
                await using var connection = new NpgsqlConnection(settings.Waiting(database));
                await connection.OpenAsync(cancellationToken);
                await using var command = new NpgsqlCommand("SELECT current_setting('app.version', true)", connection);
                written = await command.ExecuteScalarAsync(cancellationToken) as string;
            }
            catch (PostgresException error) when (error.SqlState == PostgresErrorCodes.InvalidCatalogName)
            {
                written = null;
            }
            catch (Exception error) when (error is NpgsqlException or SocketException or TimeoutException)
            {
                var (reason, remedy) = (error as PostgresException)?.SqlState switch
                {
                    PostgresErrorCodes.InvalidPassword or PostgresErrorCodes.InvalidAuthorizationSpecification =>
                        ("Postgres 不認得設定檔裡的密碼。", "把 settings 資料夾裡的設定檔換回建資料庫時寫好的那一份，再重新啟動 Kunigo。"),
                    PostgresErrorCodes.CannotConnectNow => ("Postgres 正在啟動或關閉。", "等一下，連上之後會自己恢復。"),
                    PostgresErrorCodes.TooManyConnections => ("Postgres 的連線用完了。", "連得上之後會自己恢復；一直這樣就把 Postgres 的 max_connections 調大。"),
                    { } => ($"Postgres 不讓 Kunigo 連進去：{((PostgresException)error).MessageText}", "照原因處理，連上之後會自己恢復。"),
                    _ => ("Postgres 沒有回應：它沒有開著，或設定檔裡的 Host、Port 不對。", "把 Postgres 打開，連上之後會自己恢復；改了設定檔的，重新啟動 Kunigo。"),
                };

                return new Fault { title = "Kunigo 連不上資料庫", reason = reason, remedy = remedy };
            }

            if (string.IsNullOrEmpty(written))
            {
                return new Fault
                {
                    title = "還沒有 Kunigo 的資料庫",
                    reason = "這個 Postgres 裡沒有建好的 Kunigo 資料庫。",
                    remedy = "在放 Kunigo 的資料夾執行下面這一行；用 Docker 的執行 docker compose up -d。",
                    command = Line,
                };
            }

            var theirs = Short(Version.Parse(written));
            if (theirs < Mine)
            {
                return new Fault
                {
                    title = "資料庫還沒更新",
                    reason = $"程式是 {Mine}，資料庫還是 {theirs}。",
                    remedy = "在放 Kunigo 的資料夾執行下面這一行；用 Docker 的執行 docker compose up -d。",
                    command = Line,
                };
            }

            if (theirs > Mine)
            {
                return new Fault
                {
                    title = "程式比資料庫舊",
                    reason = $"程式是 {Mine}，資料庫已經是 {theirs}。",
                    remedy = $"把 bin 換成 {theirs} 那一版的，再啟動。",
                };
            }
        }

        return null;
    }

    /// <summary>等資料庫：等到能做事；每換一個原因就講一次，已經講過的那一個不重講</summary>
    public async Task WaitAsync(Action<Fault> tell, Fault? first, CancellationToken cancellationToken)
    {
        var told = first?.ToString();
        while (await QueryFaultAsync(cancellationToken) is { } fault)
        {
            if (fault.ToString() != told)
            {
                told = fault.ToString();
                tell(fault);
            }

            await Task.Delay(Gap, cancellationToken);
        }
    }

    /// <summary>連線中途斷掉：這一次錯是 Postgres 關掉、重開造成的，不是查詢寫錯或跑太久</summary>
    public static bool IsCut(Exception? error) => error switch
    {
        null => false,
        PostgresException refused => refused.SqlState.StartsWith("57P", StringComparison.Ordinal) || refused.SqlState.StartsWith("08", StringComparison.Ordinal),
        NpgsqlException { InnerException: TimeoutException } => false,
        NpgsqlException => true,
        _ => IsCut(error.InnerException),
    };

    /// <summary>三個數字的寫法：版本只比這三個</summary>
    private static Version Short(Version version) => new(version.Major, version.Minor, Math.Max(version.Build, 0));
}

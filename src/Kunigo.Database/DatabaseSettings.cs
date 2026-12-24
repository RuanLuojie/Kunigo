using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Configuration.Json;
using Npgsql;

namespace Kunigo.Database;

/// <summary>資料庫在哪裡：讓每一支程式照自己的設定檔連資料庫</summary>
public sealed class DatabaseSettings
{
    /// <summary>設定：設定檔和環境變數合起來的每一格</summary>
    public IConfiguration Configuration { get; }

    /// <summary>這支程式怎麼連：帳號、記事件用的名字、最多幾條連線</summary>
    private readonly NpgsqlConnectionStringBuilder shape;

    /// <summary>不能用的原因：設定檔不見、寫壞、少填；都對是空的</summary>
    public Fault? Fault { get; }

    /// <summary>讀設定檔：設定檔放在 bin 旁邊的 settings，環境變數蓋過它</summary>
    public DatabaseSettings(IConfigurationManager configuration, string program, string username, string application, int size)
    {
        Configuration = configuration;
        shape = new NpgsqlConnectionStringBuilder { Username = username, ApplicationName = application, MaxPoolSize = size, MaxAutoPrepare = 100, GssEncryptionMode = GssEncryptionMode.Disable };

        var path = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "settings", program, "settings.json"));
        try
        {
            var file = new JsonConfigurationSource { Path = path, Optional = true };
            file.ResolveFileProvider();
            configuration.Sources.Insert(0, file);
        }
        catch (InvalidDataException error)
        {
            configuration.Sources.RemoveAt(0);
            Fault = new Fault { title = "Kunigo 看不懂設定檔", reason = $"{path}：{error.GetBaseException().Message}", remedy = "照旁邊的 settings.example.json 改好，再啟動一次。" };

            return;
        }

        var missing = new[] { "Database:Host", "Database:Port", "Database:Password" }.Where(key => string.IsNullOrWhiteSpace(configuration[key])).ToList();
        if (missing.Count > 0)
        {
            Fault = File.Exists(path)
                ? new Fault { title = "Kunigo 的設定檔少填了", reason = $"{path} 沒有 {string.Join("、", missing.Select(key => key.Replace(":", " 的 ", StringComparison.Ordinal)))}", remedy = "照旁邊的 settings.example.json 補上，再啟動一次。" }
                : new Fault { title = "Kunigo 找不到設定檔", reason = $"沒有 {path}", remedy = "在放 Kunigo 的資料夾執行下面這一行，會寫好這個檔、打開 Kunigo；用 Docker 的執行 docker compose run --rm setup -f database/Postgres/settings.sql，再執行 docker compose restart。", command = DatabaseVersion.Line };
        }
        else if (!int.TryParse(configuration["Database:Port"], out _))
        {
            Fault = new Fault { title = "Kunigo 看不懂設定檔", reason = $"{path} 的 Database 的 Port 要是數字", remedy = "改好，再啟動一次。" };
        }
    }

    /// <summary>讀寫用的連線：連到哪一個庫</summary>
    public string Pooled(string database) => Shape(database).ConnectionString;

    /// <summary>聽通知用的連線：一直開著，不跟讀寫的共用</summary>
    public string Listening(string database)
    {
        var text = Shape(database);
        text.Pooling = false;
        text.KeepAlive = 30;

        return text.ConnectionString;
    }

    /// <summary>等資料庫用的連線：看一眼就關，更新資料庫時不算還開著</summary>
    public string Waiting(string database)
    {
        var text = Shape(database);
        text.Pooling = false;
        text.Timeout = 5;
        text.ApplicationName = "waiting";

        return text.ConnectionString;
    }

    /// <summary>一條連線的寫法</summary>
    private NpgsqlConnectionStringBuilder Shape(string database) => new(shape.ConnectionString)
    {
        Host = Configuration["Database:Host"],
        Port = int.Parse(Configuration["Database:Port"]!, System.Globalization.CultureInfo.InvariantCulture),
        Password = Configuration["Database:Password"],
        Database = database,
    };
}

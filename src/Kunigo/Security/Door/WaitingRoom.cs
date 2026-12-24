using System.Net;
using System.Net.NetworkInformation;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Unicode;
using Microsoft.AspNetCore.Connections;
using Npgsql;
using Kunigo.Database;

namespace Kunigo.Security.Door;

/// <summary>等候的地方：資料庫還不能用時，打開站台的人看得到原因和怎麼辦</summary>
public static class WaitingRoom
{
    /// <summary>寫進網頁的字：中文照原樣</summary>
    private static readonly HtmlEncoder Text = HtmlEncoder.Create(UnicodeRanges.All);

    /// <summary>那一頁：連樣式都在同一個檔裡</summary>
    private static readonly string Page = new StreamReader(typeof(WaitingRoom).Assembly.GetManifestResourceStream("Waiting.html")!).ReadToEnd();

    /// <summary>自己這一台的位址：這台電腦自己；跑在容器裡的，再加上這個容器接著的每一段網路</summary>
    public static readonly IPNetwork[] Near =
    [
        IPNetwork.Parse("127.0.0.0/8"),
        IPNetwork.Parse("::1/128"),
        .. Environment.GetEnvironmentVariable("DOTNET_RUNNING_IN_CONTAINER") == "true"
            ? NetworkInterface.GetAllNetworkInterfaces()
                .SelectMany(one => one.GetIPProperties().UnicastAddresses)
                .Where(one => !IPAddress.IsLoopback(one.Address) && !one.Address.IsIPv6LinkLocal)
                .Select(one => new IPNetwork(one.Address, one.PrefixLength))
            : [],
    ];

    /// <summary>站台開在哪裡：設定檔寫的埠，只有自己這一台的位址連得進來</summary>
    public static void Listen(this IWebHostBuilder host, IConfiguration configuration) =>
        host.ConfigureKestrel(options =>
        {
            options.AddServerHeader = false;
            options.ConfigureEndpointDefaults(one => one.Use(next => context => context.RemoteEndPoint is IPEndPoint { Address: var ip } && Near.Any(range => range.Contains(ip.IsIPv4MappedToIPv6 ? ip.MapToIPv4() : ip)) ? next(context) : context.DisposeAsync().AsTask()));

            var port = Port(configuration);
            if (configuration["Site:Host"] == "*")
            {
                options.ListenAnyIP(port);
            }
            else
            {
                options.ListenLocalhost(port);
            }
        });

    /// <summary>哪一個埠：設定檔寫的，沒寫是 5080</summary>
    public static int Port(IConfiguration configuration) => configuration.GetValue("Site:Port", 5080);

    /// <summary>開到資料庫能用為止：每一個網址都是那一頁；能用了交回 true，中途被關掉是 false</summary>
    public static async Task<bool> OpenAsync(DatabaseSettings database, DatabaseVersion version)
    {
        if (await version.QueryFaultAsync(CancellationToken.None) is not { } fault)
        {
            return true;
        }

        var builder = WebApplication.CreateEmptyBuilder(new WebApplicationOptions { ContentRootPath = AppContext.BaseDirectory });
        builder.WebHost.UseKestrelCore();
        builder.WebHost.Listen(database.Configuration);

        await using var app = builder.Build();
        app.Run(context => ShowAsync(context, fault));
        await app.StartAsync();
        Console.WriteLine($"{fault}{Environment.NewLine}");

        try
        {
            await version.WaitAsync(
                one =>
                {
                    fault = one;
                    Console.WriteLine($"{one}{Environment.NewLine}");
                },
                fault,
                app.Lifetime.ApplicationStopping);
        }
        catch (OperationCanceledException)
        {
            return false;
        }

        await app.StopAsync();

        return true;
    }

    /// <summary>用到一半資料庫不能用：每一個網址都換成那一頁，直到資料庫能用；資料庫好好的照原本的錯處理</summary>
    public static IApplicationBuilder UseWaitingRoom(this IApplicationBuilder app, DatabaseVersion version)
    {
        Fault? held = null;
        var stopping = app.ApplicationServices.GetRequiredService<IHostApplicationLifetime>().ApplicationStopping;

        return app.Use(async (context, next) =>
        {
            if (held is { } known)
            {
                await ShowAsync(context, known);

                return;
            }

            try
            {
                await next();
            }
            catch (Exception error) when (!context.Response.HasStarted && !context.RequestAborted.IsCancellationRequested)
            {
                var fault = await version.QueryFaultAsync(context.RequestAborted);
                if (fault is null && !DatabaseVersion.IsCut(error))
                {
                    throw;
                }

                NpgsqlConnection.ClearAllPools();

                if (fault is null)
                {
                    fault = new Fault { title = "Kunigo 連不上資料庫", reason = "Postgres 剛才中斷了連線。", remedy = "現在連得上了，這一頁等一下自己恢復。" };
                }
                else if (Interlocked.CompareExchange(ref held, fault, null) is null)
                {
                    Console.WriteLine($"{fault}{Environment.NewLine}");
                    _ = version.WaitAsync(one => held = one, fault, stopping).ContinueWith(_ => { NpgsqlConnection.ClearAllPools(); held = null; }, TaskScheduler.Default);
                }

                context.Response.Clear();
                await ShowAsync(context, fault);
            }
        });
    }

    /// <summary>畫出來：要看網頁的拿到那一頁，其他的拿到一句話</summary>
    private static Task ShowAsync(HttpContext context, Fault fault)
    {
        var is_page = context.Request.Headers.Accept.ToString().Contains("text/html", StringComparison.Ordinal);
        context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
        context.Response.ContentType = is_page ? "text/html; charset=utf-8" : "text/plain; charset=utf-8";
        context.Response.Headers.CacheControl = "no-store";
        context.Response.Headers.ContentSecurityPolicy = "default-src 'none'; style-src 'unsafe-inline'";

        return context.Response.WriteAsync(is_page
            ? new StringBuilder(Page)
                .Replace("{title}", Text.Encode(fault.title))
                .Replace("{reason}", Text.Encode(fault.reason))
                .Replace("{remedy}", Text.Encode(fault.remedy))
                .Replace("{command}", Text.Encode(string.Concat(fault.command)))
                .ToString()
            : fault.title);
    }
}

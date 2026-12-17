using Microsoft.EntityFrameworkCore;
using Models.Edge;
using Npgsql;
using Kunigo.EdgeJob.Address;
using Kunigo.EdgeJob.Block;
using Kunigo.EdgeJob.Connection;
using Kunigo.EdgeJob.Core;
using Kunigo.EdgeJob.Inbox;

namespace Kunigo.EdgeJob.Extensions;

/// <summary>Kunigo.EdgeJob 的注入：資料庫、每一層（Store、Logic、Service）、入口都在這裡註冊</summary>
public static class ServiceExtensions
{
    /// <summary> DI注入管理 資料庫連線：edge 庫一個 DbContext，每一次開連線都寫入空的 app.account_id（AccountConnection）；mail 庫一個連線來源，只用來呼叫 mail.receive </summary>
    public static IServiceCollection DatabaseModule(this IServiceCollection services, IConfiguration configuration)
    {
        // 連線字串：啟動時讀一次，Application Name 一律 edgejob
        var databases = new Databases(configuration);
        services.AddSingleton(databases);
        services.AddSingleton<AccountConnection>();

        services.AddDbContext<EdgeDbContext>((provider, options) =>
            options.UseNpgsql(databases.Pooled(Databases.Edge)).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddKeyedSingleton(Databases.Mail, (_, _) => NpgsqlDataSource.Create(databases.Pooled(Databases.Mail)));

        return services;
    }

    /// <summary> DI注入管理 Store 功能：edge 庫與 Cloudflare </summary>
    public static IServiceCollection StoreModule(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddScoped<AddressStore>();
        services.AddScoped<BlockStore>();
        services.AddScoped<ConnectionStore>();
        services.AddScoped<InboxStore>();

        // Cloudflare：設定啟動時讀一次；每個呼叫的時限寫在 CloudflareStore 裡
        services.AddSingleton(configuration.GetSection("Cloudflare").Get<CloudflareStore.CloudflareSettings>() ?? new());
        services.AddHttpClient<CloudflareStore>(http => http.Timeout = Timeout.InfiniteTimeSpan);

        return services;
    }

    /// <summary> DI注入管理 Logic 功能 </summary>
    public static IServiceCollection LogicModule(this IServiceCollection services)
    {
        services.AddScoped<AddressLogic>();
        services.AddScoped<BlockLogic>();
        services.AddScoped<InboxLogic>();

        return services;
    }

    /// <summary> DI注入管理 Service 功能 </summary>
    public static IServiceCollection ServiceModule(this IServiceCollection services)
    {
        services.AddScoped<AddressService>();
        services.AddScoped<BlockService>();
        services.AddScoped<InboxService>();

        return services;
    }

    /// <summary> DI注入管理 入口：黑名單同步、公司信箱轉寄各自被通知叫醒，沒通知也每隔一段時間醒一次；公司信箱收信每隔一段時間醒一次 </summary>
    public static IServiceCollection RoundModule(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddSingleton(configuration.GetSection("Round").Get<RoundWorker.RoundSettings>() ?? new());
        services.AddHostedService<BlockWorker>();
        services.AddHostedService<AddressWorker>();

        // 公司信箱收信：多久拿一次寫在設定 Inbox，啟動時讀一次
        services.AddSingleton(configuration.GetSection("Inbox").Get<InboxWorker.InboxSettings>() ?? new());
        services.AddHostedService<InboxWorker>();

        return services;
    }
}

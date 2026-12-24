using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Kunigo.Database;
using Kunigo.EdgeJob.Address;
using Kunigo.EdgeJob.Connection;
using Kunigo.EdgeJob.Core;
using Kunigo.Job;
using Kunigo.EdgeJob.Firewall;
using Kunigo.EdgeJob.Inbox;
using Kunigo.EdgeJob.Range;

namespace Kunigo.EdgeJob.Extensions;

/// <summary>Kunigo.EdgeJob 的注入：註冊資料庫、每一層和入口</summary>
public static class ServiceExtensions
{
    /// <summary>資料庫的注入：shared 庫的 DbContext</summary>
    public static IServiceCollection DatabaseModule(this IServiceCollection services, DatabaseSettings database)
    {
        services.AddSingleton(database);
        services.AddSingleton<AccountConnection>();

        services.AddDbContext<SharedDbContext>((provider, options) =>
            options.UseNpgsql(database.Pooled("shared")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        return services;
    }

    /// <summary>Store 與外面服務的注入：資料存取、Cloudflare 的 Client</summary>
    public static IServiceCollection StoreModule(this IServiceCollection services)
    {
        services.AddScoped<AddressStore>();
        services.AddScoped<ConnectionStore>();
        services.AddScoped<FirewallStore>();
        services.AddScoped<InboxStore>();
        services.AddScoped<RangeStore>();

        services.AddSingleton<Turn>();
        services.AddHttpClient<CloudflareClient>(http => http.Timeout = Timeout.InfiniteTimeSpan);

        return services;
    }

    /// <summary>Logic 的注入：Cloudflare 授權、防火牆、公司信箱轉寄、收信、IP 範圍</summary>
    public static IServiceCollection LogicModule(this IServiceCollection services)
    {
        services.AddScoped<AddressLogic>();
        services.AddScoped<ConnectionLogic>();
        services.AddScoped<FirewallLogic>();
        services.AddScoped<InboxLogic>();
        services.AddScoped<RangeLogic>();

        return services;
    }

    /// <summary>Service 的注入：Cloudflare 授權、防火牆、公司信箱轉寄、收信、IP 範圍</summary>
    public static IServiceCollection ServiceModule(this IServiceCollection services)
    {
        services.AddScoped<AddressService>();
        services.AddScoped<ConnectionService>();
        services.AddScoped<FirewallService>();
        services.AddScoped<InboxService>();
        services.AddScoped<RangeService>();

        return services;
    }

    /// <summary>入口的注入：Cloudflare 授權、防火牆、公司信箱轉寄、收信、IP 範圍五塊</summary>
    public static IServiceCollection RoundModule(this IServiceCollection services)
    {
        services.AddSingleton(new RoundWorker.RoundSettings());
        services.AddHostedService<ConnectionWorker>();
        services.AddHostedService<FirewallWorker>();
        services.AddHostedService<AddressWorker>();
        services.AddHostedService<InboxWorker>();
        services.AddHostedService<RangeWorker>();

        return services;
    }
}

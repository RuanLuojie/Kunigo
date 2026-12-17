using Microsoft.EntityFrameworkCore;
using Models.Mail;
using Kunigo.MailJob.Core;
using Kunigo.MailJob.Mail;

namespace Kunigo.MailJob.Extensions;

/// <summary>寄信程式的注入：資料庫、每一層（Store、Logic、Service）、入口都在這裡註冊</summary>
public static class ServiceExtensions
{
    /// <summary> DI注入管理 資料庫連線：mail 庫一個 DbContext，每一次開連線都寫入空的 app.account_id（AccountConnection） </summary>
    public static IServiceCollection DatabaseModule(this IServiceCollection services, IConfiguration configuration)
    {
        // 連線字串：啟動時讀一次，Application Name 一律 mailjob
        var databases = new Databases(configuration);
        services.AddSingleton(databases);
        services.AddSingleton<AccountConnection>();

        services.AddDbContext<MailDbContext>((provider, options) =>
            options.UseNpgsql(databases.Pooled(Databases.Mail)).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        return services;
    }

    /// <summary> DI注入管理 Store 功能：mail 庫與寄件服務（SMTP、Resend） </summary>
    public static IServiceCollection StoreModule(this IServiceCollection services)
    {
        services.AddScoped<MailStore>();

        // 寄信：連線最多等 30 秒，連不上才分得出「信還沒交出去」；每一封的時限寫在各 Store 裡
        services.AddHttpClient<ResendStore>(http => http.Timeout = Timeout.InfiniteTimeSpan)
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler { ConnectTimeout = TimeSpan.FromSeconds(30) });
        services.AddHttpClient<SmtpStore>(http => http.Timeout = Timeout.InfiniteTimeSpan);

        return services;
    }

    /// <summary> DI注入管理 Logic 功能 </summary>
    public static IServiceCollection LogicModule(this IServiceCollection services, IConfiguration configuration)
    {
        // 設定：啟動時讀一次
        services.AddSingleton(configuration.GetSection("Mail").Get<MailLogic.MailSettings>() ?? new());
        services.AddScoped<MailLogic>();

        return services;
    }

    /// <summary> DI注入管理 Service 功能 </summary>
    public static IServiceCollection ServiceModule(this IServiceCollection services)
    {
        services.AddScoped<MailService>();

        return services;
    }

    /// <summary> DI注入管理 入口：有信排進來被叫醒、沒通知也每隔一段時間寄一輪 </summary>
    public static IServiceCollection RoundModule(this IServiceCollection services, IConfiguration configuration)
    {
        services.AddSingleton(configuration.GetSection("Round").Get<RoundWorker.RoundSettings>() ?? new());
        services.AddHostedService<MailWorker>();

        return services;
    }
}

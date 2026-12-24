using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Kunigo.Database;
using Kunigo.MailJob.Core;
using Kunigo.Job;
using Kunigo.MailJob.Mail;

namespace Kunigo.MailJob.Extensions;

/// <summary>寄信程式的注入：註冊資料庫、每一層和入口</summary>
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

    /// <summary>Store 與外面服務的注入：信件的資料存取、SMTP 和 Resend 的 Client</summary>
    public static IServiceCollection StoreModule(this IServiceCollection services)
    {
        services.AddScoped<MailStore>();

        services.AddHttpClient<ResendClient>(http => http.Timeout = Timeout.InfiniteTimeSpan)
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler { ConnectTimeout = TimeSpan.FromSeconds(30) });
        services.AddHttpClient<SmtpClient>(http => http.Timeout = Timeout.InfiniteTimeSpan);

        return services;
    }

    /// <summary>Logic 的注入：寄信</summary>
    public static IServiceCollection LogicModule(this IServiceCollection services)
    {
        services.AddSingleton(new MailLogic.MailSettings());
        services.AddScoped<MailLogic>();

        return services;
    }

    /// <summary>Service 的注入：寄信</summary>
    public static IServiceCollection ServiceModule(this IServiceCollection services)
    {
        services.AddScoped<MailService>();

        return services;
    }

    /// <summary>入口的注入：寄信</summary>
    public static IServiceCollection RoundModule(this IServiceCollection services)
    {
        services.AddSingleton(new RoundWorker.RoundSettings());
        services.AddHostedService<MailWorker>();

        return services;
    }
}

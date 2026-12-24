using System.Collections.Concurrent;
using System.Data.Common;
using System.Net;
using System.Security.Claims;
using System.Text.Encodings.Web;
using System.Text.Json.Serialization.Metadata;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.DataProtection.KeyManagement;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Options;
using Models.Shared;
using Models.Kunigo;
using Npgsql;
using Kunigo.Areas.Saas.Client;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Areas.Saas.Store;
using Kunigo.Database;
using Kunigo.Security.Audit;
using Kunigo.Security.Block;
using Kunigo.Security.Door;
using Kunigo.Security.Grant;
using Kunigo.Security.Ticket;
using Kunigo.Vector;

namespace Kunigo.Extensions;

/// <summary>全站的注入：每個區域的功能頁、每個請求都經過的防禦（Security/）、向量（Vector/）都在這裡註冊</summary>
public static class ServiceExtensions
{
    /// <summary>Store 註冊：每一支碰資料庫或外部服務的型別</summary>
    public static IServiceCollection StoreModule(this IServiceCollection services)
    {
        services.AddScoped<AuthorizeStore>();
        services.AddHttpClient<CloudflareClient>();
        services.AddHttpClient<ConnectClient>();
        services.AddScoped<SettingsStore>();
        services.AddScoped<BrandStore>();
        services.AddScoped<TestMailStore>();
        services.AddScoped<BanStore>();
        services.AddScoped<CatalogStore>();
        services.AddScoped<WatchStore>();
        services.AddScoped<PmStore>();
        services.AddScoped<DesignStore>();
        services.AddScoped<QuotationStore>();
        services.AddScoped<ContractStore>();
        services.AddScoped<MailStore>();
        services.AddScoped<MailTemplateStore>();
        services.AddScoped<SiteStyleStore>();
        services.AddScoped<MessengerStore>();
        services.AddScoped<OrgStore>();
        services.AddScoped<ChangeStore>();
        services.AddScoped<AccessStore>();
        services.AddScoped<LayoutStore>();
        services.AddScoped<HelpStore>();
        services.AddScoped<AuditStore>();
        services.AddScoped<BlockStore>();
        services.AddScoped<DoorStore>();
        services.AddScoped<GrantStore>();
        services.AddScoped<VectorStore>();

        return services;
    }

    /// <summary>Logic 註冊：每一個功能的商業邏輯</summary>
    public static IServiceCollection LogicModule(this IServiceCollection services)
    {
        services.AddScoped<AuthorizeLogic>();
        services.AddScoped<DevicesLogic>();
        services.AddScoped<SettingsLogic>();
        services.AddScoped<SupportLogic>();
        services.AddScoped<TestMailLogic>();
        services.AddScoped<BanLogic>();
        services.AddScoped<CatalogLogic>();
        services.AddScoped<WatchLogic>();
        services.AddScoped<CustomerLogic>();
        services.AddScoped<PmLogic>();
        services.AddScoped<DesignLogic>();
        services.AddScoped<ContractLogic>();
        services.AddScoped<MailLogic>();
        services.AddScoped<MailTemplateLogic>();
        services.AddScoped<SiteStyleLogic>();
        services.AddScoped<WebMailLogic>();
        services.AddScoped<MessengerLogic>();
        services.AddScoped<OrgLogic>();
        services.AddScoped<TicketLogic>();
        services.AddScoped<AuditLogic>();
        services.AddScoped<BlockLogic>();
        services.AddScoped<DoorLogic>();
        services.AddScoped<HelpLogic>();
        services.AddScoped<VectorLogic>();
        services.AddScoped<GrantLogic>();
        services.AddScoped<LayoutLogic>();

        return services;
    }

    /// <summary>Service 註冊：每一個功能交給入口的那一層，和外框、授權查詢</summary>
    public static IServiceCollection ServiceModule(this IServiceCollection services, IConfiguration configuration)
    {

        services.AddScoped<AuthorizeService>();
        services.AddScoped<DevicesService>();
        services.AddScoped<SettingsService>();
        services.AddScoped<SupportService>();
        services.AddScoped<TestMailService>();
        services.AddScoped<BanService>();
        services.AddScoped<CatalogService>();
        services.AddScoped<WatchService>();
        services.AddScoped<CustomerService>();
        services.AddScoped<PmService>();
        services.AddScoped<DesignService>();
        services.AddScoped<ContractService>();
        services.AddScoped<MailService>();
        services.AddScoped<MailTemplateService>();
        services.AddScoped<SiteStyleService>();
        services.AddScoped<WebMailService>();
        services.AddScoped<MessengerService>();
        services.AddScoped<OrgService>();
        services.AddScoped<TicketService>();
        services.AddScoped<AuditService>();
        services.AddScoped<BlockService>();
        services.AddScoped<DoorService>();
        services.AddScoped<HelpService>();
        services.AddScoped<VectorService>();

        services.AddScoped<GrantService>();

        services.AddScoped<LayoutService>();
        services.AddScoped<Layout>();

        return services;
    }

    /// <summary>自己的畫面：架站的人放在 Own/ 裡的 Store、Logic、Service 每一支都註冊</summary>
    public static IServiceCollection OwnModule(this IServiceCollection services)
    {
        foreach (var one in typeof(ServiceExtensions).Assembly.GetTypes().Where(one => one is { IsClass: true, IsAbstract: false, Namespace: "Kunigo.Own" } && new[] { "Store", "Logic", "Service" }.Any(end => one.Name.EndsWith(end, StringComparison.Ordinal))))
        {
            services.AddScoped(one);
        }

        return services;
    }

    /// <summary>資料庫連線：shared 庫（人員、登入、信件、事件）、kunigo 庫（通訊、案件、保險箱、向量）和即時更新的監聽，每一次開連線都寫入登入的人（AccountConnection）</summary>
    public static IServiceCollection DatabaseModule(this IServiceCollection services, DatabaseSettings database)
    {
        var shared = database.Pooled("shared");
        var kunigo = database.Pooled("kunigo");

        var sharedTurn = new ConnectionTurn(new NpgsqlConnectionStringBuilder(shared));
        var kunigoTurn = new ConnectionTurn(new NpgsqlConnectionStringBuilder(kunigo));

        services.AddHttpContextAccessor();
        services.AddSingleton<AccountConnection>();
        services.AddSingleton<RefusedWrite>();

        services.AddDbContext<SharedDbContext>((provider, options) =>
            options.UseNpgsql(shared).AddInterceptors(sharedTurn, provider.GetRequiredService<AccountConnection>(), provider.GetRequiredService<RefusedWrite>()));

        services.AddDbContext<KunigoDbContext>((provider, options) =>
            options.UseNpgsql(kunigo).AddInterceptors(kunigoTurn, provider.GetRequiredService<AccountConnection>(), provider.GetRequiredService<RefusedWrite>()));

        services.AddSingleton(new MessengerStore.ListenSettings { ListenConnectionString = database.Listening("kunigo") });
        services.AddSingleton<MessengerHub>();
        services.AddHostedService<MessengerListener>();

        return services;
    }

    /// <summary>路由與防偽權杖：控制器與畫面，每一個送出都驗防偽權杖和按鈕授權（GrantFilter）</summary>
    public static IServiceCollection RouteModule(this IServiceCollection services)
    {
        services.AddControllersWithViews(options =>
        {
            options.Filters.Add<AutoValidateAntiforgeryTokenAttribute>();
            options.Filters.Add<GrantFilter>();
            options.SuppressImplicitRequiredAttributeForNonNullableReferenceTypes = true;
            options.ModelBindingMessageProvider.SetAttemptedValueIsInvalidAccessor((value, _) => $"「{value}」看不懂，重新填一次");
            options.ModelBindingMessageProvider.SetNonPropertyAttemptedValueIsInvalidAccessor(value => $"「{value}」看不懂，重新填一次");
            options.ModelMetadataDetailsProviders.Add(new ColumnLimit());
            options.ModelMetadataDetailsProviders.Add(new ClearedText());
            options.ModelBinderProviders.Insert(0, new ListedFields());
            options.ValueProviderFactories.Insert(0, new JsonFields());
            options.MaxModelBindingCollectionSize = 100000;
        }).AddJsonOptions(options => options.JsonSerializerOptions.TypeInfoResolver = new DefaultJsonTypeInfoResolver { Modifiers = { ListedFields.Filled } })
        .AddViewOptions(options => options.HtmlHelperOptions.ClientValidationEnabled = false)
        .AddRazorOptions(options => options.AreaViewLocationFormats.Add("/Own/Views/{1}/{0}.cshtml"));

        services.AddAntiforgery(options =>
        {
            options.Cookie.HttpOnly = true;
            options.Cookie.SecurePolicy = CookieSecurePolicy.SameAsRequest;
            options.Cookie.SameSite = SameSiteMode.Strict;
        });

        services.AddHttpContextAccessor();

        return services;
    }

    /// <summary>防禦：封鎖名單記著的東西、例外紀錄</summary>
    public static IServiceCollection GuardModule(this IServiceCollection services)
    {
        services.AddMemoryCache();

        services.AddExceptionHandler<AuditExceptionHandler>();
        services.AddProblemDetails();

        return services;
    }

    /// <summary>登入票：票根 Cookie 加上這一次請求的 IP，對到現在算數的那一張票就是那一位</summary>
    public static IServiceCollection TicketModule(this IServiceCollection services, IHostEnvironment environment)
    {
        services.AddDataProtection()
            .SetApplicationName("kunigo");
        services.AddSingleton<SiteKeyStore>();
        services.AddOptions<KeyManagementOptions>()
            .Configure<SiteKeyStore>((options, keys) => options.XmlRepository = keys);

        services.AddAuthentication(TicketCookie.Scheme)
            .AddScheme<AuthenticationSchemeOptions, TicketSignIn>(TicketCookie.Scheme, _ => { });

        return services;
    }

    /// <summary>向量：把文字轉成向量，自己的庫（vector）、背景服務與模型；要轉哪些文字由 vw_embedding 的 source 列決定</summary>
    public static IServiceCollection VectorModule(this IServiceCollection services, DatabaseSettings database, IHostEnvironment environment)
    {
        var settings = new VectorWorker.VectorSettings { ListenConnectionString = database.Listening("kunigo") };
        services.AddSingleton(settings);

        services.AddSingleton(new VectorEncoder(Path.Combine(environment.ContentRootPath, settings.ModelPath), settings.Model));

        services.AddHostedService<VectorWorker>();

        return services;
    }

    #region 連線

    /// <summary>輪流用連線：同時來的請求比連線多時先排隊，放掉連線的那一個直接叫醒下一個，再多人一起來也輪得完</summary>
    public class ConnectionTurn(NpgsqlConnectionStringBuilder settings) : DbConnectionInterceptor
    {
        /// <summary>空的連線：現在還有幾條能用</summary>
        private readonly SemaphoreSlim free = new(settings.MaxPoolSize);

        /// <summary>用著的連線：輪到的是哪幾條</summary>
        private readonly ConcurrentDictionary<DbConnection, bool> held = new();

        /// <summary>要開連線：等到輪到，等太久就不等了</summary>
        public override InterceptionResult ConnectionOpening(DbConnection connection, ConnectionEventData eventData, InterceptionResult result)
        {
            held[connection] = free.Wait(TimeSpan.FromSeconds(settings.Timeout)) ? true : throw new TimeoutException($"{settings.Database} 的 {settings.MaxPoolSize} 條連線 {settings.Timeout} 秒內都有人用");

            return result;
        }

        /// <summary>用完了：讓給下一個</summary>
        public override void ConnectionClosed(DbConnection connection, ConnectionEndEventData eventData) => Leave(connection);

        /// <summary>沒開成：讓給下一個</summary>
        public override void ConnectionFailed(DbConnection connection, ConnectionErrorEventData eventData) => Leave(connection);

        /// <summary>讓出來：叫醒排隊的下一個</summary>
        private void Leave(DbConnection connection)
        {
            if (held.TryRemove(connection, out _))
            {
                free.Release();
            }
        }
    }

    /// <summary>每一次開連線都把登入的人的帳號編號寫進連線設定 app.account_id：每張表的 Row-Level Security 照它決定看得到哪幾列；這一次請求的 IP、票根雜湊（app.ip、app.ticket）與站台的向量模型（app.embedding_model）一起寫，給 vw_ 挑列</summary>
    public class AccountConnection(IHttpContextAccessor accessor, VectorWorker.VectorSettings vector) : DbConnectionInterceptor
    {
        /// <summary>開好連線（同步）：寫入登入的人</summary>
        public override void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
        {
            using var command = Command(connection);
            command.ExecuteNonQuery();
        }

        /// <summary>開好連線（非同步）：寫入登入的人</summary>
        public override async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
        {
            await using var command = Command(connection);
            await command.ExecuteNonQueryAsync(cancellationToken);
        }

        /// <summary>寫入連線設定的那一句：登入的帳號編號、這一次請求的 IP、票根 Cookie 的 SHA-256（十六進位）、站台的向量模型、這一次請求的編號、登入用的裝置名稱、是哪一次登入、這一次請求送來的每一項；沒有的是空字串</summary>
        private DbCommand Command(DbConnection connection)
        {
            var command = connection.CreateCommand();
            command.CommandText = "SELECT set_config('app.account_id', @account, false), set_config('app.ip', @ip, false), set_config('app.ticket', @ticket, false), set_config('app.embedding_model', @model, false), set_config('app.trace', @trace, false), set_config('app.device', @device, false), set_config('app.login', @login, false), set_config('app.visit', @visit, false)";
            command.Parameters.Add(new NpgsqlParameter("account", accessor.HttpContext?.User.AccountId() is > 0 and var id ? id.ToString(System.Globalization.CultureInfo.InvariantCulture) : string.Empty));
            command.Parameters.Add(new NpgsqlParameter("ip", string.Concat(accessor.HttpContext?.Connection.RemoteIpAddress)));
            command.Parameters.Add(new NpgsqlParameter("ticket", TicketCookie.Hash(accessor.HttpContext?.Request.Cookies[TicketCookie.Name])));
            command.Parameters.Add(new NpgsqlParameter("model", vector.Model));
            command.Parameters.Add(new NpgsqlParameter("trace", string.Concat(accessor.HttpContext?.TraceIdentifier)));
            command.Parameters.Add(new NpgsqlParameter("device", string.Concat(accessor.HttpContext?.User.Device())));
            command.Parameters.Add(new NpgsqlParameter("login", string.Concat(accessor.HttpContext?.User.Ticket())));
            command.Parameters.Add(new NpgsqlParameter("visit", string.Concat(accessor.HttpContext?.CarriedText())));

            return command;
        }
    }

    /// <summary>沒寫成的列：資料庫擋下的那幾列放掉，同一次請求後面的寫入（例：記事件）不會再送一次</summary>
    public class RefusedWrite : SaveChangesInterceptor
    {
        /// <summary>沒寫成（同步）：放掉那幾列</summary>
        public override void SaveChangesFailed(DbContextErrorEventData eventData) => eventData.Context!.ChangeTracker.Clear();

        /// <summary>沒寫成（非同步）：放掉那幾列</summary>
        public override Task SaveChangesFailedAsync(DbContextErrorEventData eventData, CancellationToken cancellationToken = default)
        {
            eventData.Context!.ChangeTracker.Clear();

            return Task.CompletedTask;
        }

        /// <summary>要改、要刪的那一列已經不在（同步）：放掉那幾列</summary>
        public override InterceptionResult ThrowingConcurrencyException(ConcurrencyExceptionEventData eventData, InterceptionResult result)
        {
            eventData.Context!.ChangeTracker.Clear();

            return result;
        }

        /// <summary>要改、要刪的那一列已經不在（非同步）：放掉那幾列</summary>
        public override ValueTask<InterceptionResult> ThrowingConcurrencyExceptionAsync(ConcurrencyExceptionEventData eventData, InterceptionResult result, CancellationToken cancellationToken = default)
        {
            eventData.Context!.ChangeTracker.Clear();

            return ValueTask.FromResult(result);
        }
    }

    #endregion

    #region 登入票

    /// <summary>每一個請求認人：票根的雜湊和這一次的 IP（開連線時寫進連線設定）都對到同一張算數的票才算登入；對不到就當沒登入，要不要登入由授權（Security/Grant）決定</summary>
    public class TicketSignIn(IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder, TicketService sev)
        : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        /// <summary>認人：照票根雜湊和這一次的 IP 認出登入的是誰</summary>
        protected override Task<AuthenticateResult> HandleAuthenticateAsync() =>
            Task.FromResult(sev.LoadRecognized() is { } one
                ? AuthenticateResult.Success(new AuthenticationTicket(
                    new ClaimsPrincipal(new ClaimsIdentity(
                        [
                            new Claim(ClaimTypes.NameIdentifier, one.account_id.ToString(System.Globalization.CultureInfo.InvariantCulture)),
                            new Claim(ClaimTypes.Name, one.name),
                            new Claim(ClaimTypes.Email, one.email),
                            new Claim(ClaimsExtensions.EmployeeClaim, one.employee_no),
                            new Claim(ClaimsExtensions.TicketClaim, one.code),
                            new Claim(ClaimsExtensions.DeviceClaim, one.title),
                        ],
                        Scheme.Name)),
                    Scheme.Name))
                : AuthenticateResult.NoResult());
    }

    #endregion
}

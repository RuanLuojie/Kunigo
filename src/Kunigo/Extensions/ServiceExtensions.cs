using System.Data.Common;
using System.Net;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.DataProtection.KeyManagement;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Options;
using Models.Access;
using Models.Event;
using Models.Mail;
using Models.Person;
using Models.Vector;
using Npgsql;
using Pgvector.EntityFrameworkCore;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Service;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Block;
using Kunigo.Security.Grant;
using Kunigo.Security.Ticket;
using Kunigo.Vector;

namespace Kunigo.Extensions;

/// <summary>全站的注入：每個區域的功能頁、每個請求都經過的防禦（Security/）、向量（Vector/）都在這裡註冊</summary>
public static class ServiceExtensions
{
    /// <summary> DI注入管理 Store 功能 </summary>
    public static IServiceCollection StoreModule(this IServiceCollection services)
    {
        // 登入要碰外面（Have I Been Pwned），一個請求一個 HttpClient
        services.AddHttpClient<AuthorizeStore>();
        // 監控台的設定要拿權杖問 Cloudflare
        services.AddHttpClient<SettingsStore>();
        services.AddScoped<BrandStore>();
        services.AddScoped<TestMailStore>();
        services.AddScoped<BanStore>();
        services.AddScoped<CatalogStore>();
        services.AddScoped<WatchStore>();
        services.AddScoped<PmStore>();
        services.AddScoped<DesignStore>();
        services.AddScoped<MailStore>();
        services.AddScoped<MessengerStore>();
        services.AddScoped<OrgStore>();
        services.AddScoped<ChangeStore>();
        services.AddScoped<TicketStore>();
        services.AddScoped<LayoutStore>();
        services.AddScoped<DevicesStore>();
        services.AddScoped<AuditStore>();
        services.AddScoped<BlockStore>();
        services.AddScoped<GrantStore>();
        services.AddScoped<VectorStore>();

        return services;
    }

    /// <summary> DI注入管理 Logic 功能 </summary>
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
        services.AddScoped<MailLogic>();
        services.AddScoped<WebMailLogic>();
        services.AddScoped<MessengerLogic>();
        services.AddScoped<OrgLogic>();
        services.AddScoped<TicketLogic>();

        return services;
    }

    /// <summary> DI注入管理 Service 功能 </summary>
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
        services.AddScoped<MailService>();
        services.AddScoped<WebMailService>();
        services.AddScoped<MessengerService>();
        services.AddScoped<OrgService>();
        services.AddScoped<TicketService>();
        services.AddScoped<AuditService>();
        services.AddScoped<BlockService>();

        // 授權：一個請求一個實體，同一請求只查一次 vw_grant
        services.AddScoped<GrantService>();

        // 登入後每一頁的外框
        services.AddScoped<Layout>();

        return services;
    }

    /// <summary> DI注入管理 資料庫連線：登入（access）、人員（person）、事件（event）、向量（vector），和監控台的設定寫的寄信（mail）、edge、service，通訊的保險箱（vault）和即時更新的監聽，每一次開連線都寫入登入的人（AccountConnection） </summary>
    public static IServiceCollection DatabaseModule(this IServiceCollection services, IConfiguration configuration)
    {
        // 開連線時要知道這一次請求是誰登入
        services.AddHttpContextAccessor();
        services.AddSingleton<AccountConnection>();

        services.AddDbContext<AccessDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Access")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddDbContext<PersonDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Person")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddDbContext<EventDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Event")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddDbContext<VectorDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Vector"), npgsql => npgsql.UseVector()).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        // 監控台的設定：寄件服務（mail）、Cloudflare（edge）各在自己的庫；客戶、案件在 service 庫
        services.AddDbContext<MailDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Mail")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddDbContext<Models.Edge.EdgeDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Edge")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        services.AddDbContext<Models.Service.ServiceDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Service")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        // 通訊的鑰匙：每位人員的保險箱（vault），站台只存加密後的內容，解開在主人的瀏覽器做
        services.AddDbContext<Models.Vault.VaultDbContext>((provider, options) =>
            options.UseNpgsql(configuration.GetConnectionString("Vault")).AddInterceptors(provider.GetRequiredService<AccountConnection>()));

        // 通訊的即時更新：監聽 service 庫的 message_changed，用獨立一條不進連線池的連線；全站一份，推給開著通訊的每一位
        services.AddSingleton(new MessengerListener.ListenSettings { ListenConnectionString = new NpgsqlConnectionStringBuilder(configuration.GetConnectionString("Service")) { Pooling = false, KeepAlive = 30 }.ConnectionString });
        services.AddSingleton<MessengerListener>();
        services.AddHostedService(provider => provider.GetRequiredService<MessengerListener>());

        return services;
    }

    /// <summary> DI注入管理 路由與防偽權杖 </summary>
    /// <remarks>登入票放在 Cookie，跨站送出的表單也會帶著它，所以每一個非安全方法預設就驗防偽權杖，新增動作不必逐個掛屬性。</remarks>
    public static IServiceCollection RouteModule(this IServiceCollection services)
    {
        services.AddControllersWithViews(options =>
        {
            options.Filters.Add<AutoValidateAntiforgeryTokenAttribute>();
            // 每一顆按鈕的授權
            options.Filters.Add<GrantFilter>();
        });

        services.AddAntiforgery(options =>
        {
            options.Cookie.HttpOnly = true;
            // 正式機經通道進來，是不是 HTTPS 看通道送的 X-Forwarded-Proto（GuardModule）
            options.Cookie.SecurePolicy = CookieSecurePolicy.SameAsRequest;
            options.Cookie.SameSite = SameSiteMode.Strict;
        });

        // 請求外取得目前請求：GrantTagHelper
        services.AddHttpContextAccessor();

        return services;
    }

    /// <summary> DI注入管理 防禦：代理位址還原、封鎖名單、例外紀錄 </summary>
    /// <remarks>
    /// 每個區域的每個請求都經過，Program.cs 依序掛上：紀錄（AuditMiddleware）→ 封鎖（BlockMiddleware）→ 認人 → 授權（GrantMiddleware）。
    /// 封鎖讀 vw_block（Audit 寫進 event_log 的事件照 detection_rule 判定後寫進 block_list），並問資料庫這個請求的內容中了哪幾條偵測規則，符合回 403；同一個來源大量請求也由偵測規則擋；
    /// 未處理的例外由 AuditExceptionHandler 寫一列，回應交由 ProblemDetails。設定都在啟動時讀一次。
    /// </remarks>
    public static IServiceCollection GuardModule(this IServiceCollection services, IConfiguration configuration)
    {
        // 對方的 IP 與是不是 HTTPS：只收通道程式（cloudflared）放的 CF-Connecting-IP、X-Forwarded-Proto；預設信任的本機網段先清掉，只留設定 Security:Tunnel 列的位址，
        // 別的位址送來的 CF-Connecting-IP 不採用，IP 就是連線本身的位址（票只在登入那一次的網段算數，這一格不能讓人偽造）
        var tunnel = configuration.GetSection("Security:Tunnel").Get<string[]>()!;
        services.Configure<ForwardedHeadersOptions>(options =>
        {
            options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
            options.ForwardedForHeaderName = "CF-Connecting-IP";
            options.KnownIPNetworks.Clear();
            options.KnownProxies.Clear();

            foreach (var one in tunnel)
            {
                options.KnownProxies.Add(IPAddress.Parse(one));
            }
        });

        // 封鎖名單：整份快取
        services.AddMemoryCache();
        services.Configure<BlockStore.BlockSetting>(configuration.GetSection("Security"));

        // 例外紀錄
        services.AddExceptionHandler<AuditExceptionHandler>();
        services.AddProblemDetails();

        return services;
    }

    /// <summary> DI注入管理 登入票：票根 Cookie 加上這一次請求的 IP，對到現在算數的那一張票就是那一位 </summary>
    /// <remarks>站台金鑰保護防偽權杖：存在 access 庫（SiteKeyStore），不存在跑站台的機器上，換版、重啟不會讓已經打開的表單失效。</remarks>
    public static IServiceCollection TicketModule(this IServiceCollection services, IConfiguration configuration, IHostEnvironment environment)
    {
        services.AddDataProtection()
            .SetApplicationName(configuration["Auth:ApplicationName"]!);
        services.AddOptions<KeyManagementOptions>()
            .Configure<IServiceScopeFactory>((options, scopes) => options.XmlRepository = new SiteKeyStore(scopes));

        services.AddAuthentication(TicketLogic.Scheme)
            .AddScheme<AuthenticationSchemeOptions, TicketSignIn>(TicketLogic.Scheme, _ => { });

        return services;
    }

    /// <summary> DI注入管理 使用說明：整份文件啟動時從 Docs/help.json 讀一次，全站共用一份 </summary>
    public static IServiceCollection HelpModule(this IServiceCollection services, IHostEnvironment environment)
    {
        services.AddSingleton(HelpBook.Load(Path.Combine(environment.ContentRootPath, "Docs", "help.json")));

        return services;
    }

    /// <summary> DI注入管理 向量：把文字轉成向量，自己的庫（vector）、背景服務與模型；要轉哪些文字由 vw_embedding_source 決定 </summary>
    /// <remarks>模型在啟動時載入一次，全站共用一份（VectorEncoder），模型資料夾照內容根目錄找；背景服務補上待轉的向量（VectorService）。
    /// 各功能要用向量：讀結果的只讀自己庫裡 join 了 embedding 的 vw_；要當下查詢的注入 VectorEncoder 呼叫 Encode。</remarks>
    public static IServiceCollection VectorModule(this IServiceCollection services, IConfiguration configuration, IHostEnvironment environment)
    {
        // 設定：啟動時讀一次；監聽通知用獨立一條不進連線池的連線
        var settings = configuration.GetSection("Vector").Get<VectorService.VectorSettings>()!;
        settings.ListenConnectionString = new NpgsqlConnectionStringBuilder(configuration.GetConnectionString("Vector")) { Pooling = false }.ConnectionString;
        services.AddSingleton(settings);

        // 模型：載入一次
        services.AddSingleton(new VectorEncoder(Path.Combine(environment.ContentRootPath, settings.ModelPath), settings.Model));

        services.AddHostedService<VectorService>();

        return services;
    }

    #region 連線

    /// <summary>每一次開連線都把登入的人的帳號編號寫進連線設定 app.account_id：每張表的 Row-Level Security 照它決定看得到哪幾列</summary>
    /// <remarks>連線池會重用連線，所以每次開都重寫；還沒登入、還沒認完人，或背景工作（沒有這一次請求）寫空字串，只看得到 account_id 是空的列。</remarks>
    public class AccountConnection(IHttpContextAccessor accessor) : DbConnectionInterceptor
    {
        /// <summary>開好連線（同步）：寫入登入的人</summary>
        /// <param name="connection">剛開好的連線</param>
        /// <param name="eventData">開連線的事件資料</param>
        public override void ConnectionOpened(DbConnection connection, ConnectionEndEventData eventData)
        {
            using var command = Command(connection);
            command.ExecuteNonQuery();
        }

        /// <summary>開好連線（非同步）：寫入登入的人</summary>
        /// <param name="connection">剛開好的連線</param>
        /// <param name="eventData">開連線的事件資料</param>
        /// <param name="cancellationToken">取消</param>
        public override async Task ConnectionOpenedAsync(DbConnection connection, ConnectionEndEventData eventData, CancellationToken cancellationToken = default)
        {
            await using var command = Command(connection);
            await command.ExecuteNonQueryAsync(cancellationToken);
        }

        /// <summary>寫入 app.account_id 的那一句：登入的帳號編號；沒登入是空字串</summary>
        /// <param name="connection">剛開好的連線</param>
        private DbCommand Command(DbConnection connection)
        {
            var command = connection.CreateCommand();
            command.CommandText = "SELECT set_config('app.account_id', @account, false)";
            command.Parameters.Add(new NpgsqlParameter("account", new[] { accessor.HttpContext?.User.AccountId() ?? 0 }
                .Where(id => id > 0)
                .Select(id => id.ToString(System.Globalization.CultureInfo.InvariantCulture))
                .DefaultIfEmpty(string.Empty)
                .First()));

            return command;
        }
    }

    #endregion

    #region 登入票

    /// <summary>每一個請求認人：票根的雜湊和這一次的 IP 都對到同一張算數的票才算登入；對不到就當沒登入，要不要登入由授權（Security/Grant）決定</summary>
    public class TicketSignIn(IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder, TicketService sev)
        : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        /// <summary>認人</summary>
        protected override Task<AuthenticateResult> HandleAuthenticateAsync() =>
            Task.FromResult(sev.LoadRecognized(Request.Cookies[TicketLogic.CookieName], TicketLogic.Address(Context.Connection.RemoteIpAddress!))
                .Take(1)
                .Select(one => AuthenticateResult.Success(new AuthenticationTicket(
                    new ClaimsPrincipal(new ClaimsIdentity(
                        [
                            new Claim(ClaimTypes.NameIdentifier, one.account_id.ToString(System.Globalization.CultureInfo.InvariantCulture)),
                            new Claim(ClaimTypes.Name, one.name),
                            new Claim(ClaimTypes.Email, one.email),
                            new Claim(ClaimsExtensions.EmployeeClaim, one.employee_no),
                            new Claim(ClaimsExtensions.TicketClaim, one.code),
                        ],
                        Scheme.Name)),
                    Scheme.Name)))
                .DefaultIfEmpty(AuthenticateResult.NoResult())
                .First());
    }

    #endregion

    #region 這一次請求

    /// <summary>這一次請求送來的每一項（處理之前就知道的）：標頭原樣，沒送是空的；Cloudflare 規則加的標頭用 x-edge- 開頭</summary>
    /// <param name="context">這一次請求</param>
    public static AuditLogic.Visit Visit(this HttpContext context)
    {
        // 一個標頭的值；沒送是空的
        string? Header(string name) => new[] { context.Request.Headers[name].ToString() }.Where(one => one.Length > 0).FirstOrDefault();

        return new()
        {
            path = context.RawPath(),
            query = context.RawQuery(),
            method = context.Request.Method,
            ip_address = context.Connection.RemoteIpAddress,
            country = Header("CF-IPCountry"),
            user_agent = Header("User-Agent"),
            fetch_dest = Header("Sec-Fetch-Dest"),
            host = Header("Host"),
            http_version = context.Request.Protocol,
            client_port = context.Connection.RemotePort,
            scheme = context.Request.Scheme,
            fetch_mode = Header("Sec-Fetch-Mode"),
            fetch_site = Header("Sec-Fetch-Site"),
            fetch_user = Header("Sec-Fetch-User"),
            referer = Header("Referer"),
            origin = Header("Origin"),
            accept = Header("Accept"),
            accept_language = Header("Accept-Language"),
            accept_encoding = Header("Accept-Encoding"),
            request_type = Header("Content-Type"),
            request_length = context.Request.ContentLength,
            cache_control = Header("Cache-Control"),
            if_none_match = Header("If-None-Match"),
            if_modified_since = Header("If-Modified-Since"),
            range = Header("Range"),
            sec_purpose = Header("Sec-Purpose"),
            priority = Header("Priority"),
            gpc = Header("Sec-GPC"),
            dnt = Header("DNT"),
            has_cookie = context.Request.Headers.Cookie.Count > 0,
            ua_brands = Header("Sec-CH-UA"),
            ua_full_version = Header("Sec-CH-UA-Full-Version-List"),
            platform = Header("Sec-CH-UA-Platform"),
            platform_version = Header("Sec-CH-UA-Platform-Version"),
            mobile = Header("Sec-CH-UA-Mobile"),
            model = Header("Sec-CH-UA-Model"),
            arch = Header("Sec-CH-UA-Arch"),
            bitness = Header("Sec-CH-UA-Bitness"),
            viewport_width = Header("Sec-CH-Viewport-Width"),
            dpr = Header("Sec-CH-DPR"),
            device_memory = Header("Sec-CH-Device-Memory"),
            ect = Header("ECT"),
            rtt = Header("RTT"),
            downlink = Header("Downlink"),
            save_data = Header("Save-Data"),
            color_scheme = Header("Sec-CH-Prefers-Color-Scheme"),
            reduced_motion = Header("Sec-CH-Prefers-Reduced-Motion"),
            cf_ray = Header("CF-Ray"),
            city = Header("cf-ipcity"),
            region = Header("cf-region"),
            region_code = Header("cf-region-code"),
            postal_code = Header("cf-postal-code"),
            metro_code = Header("cf-metro-code"),
            continent = Header("cf-ipcontinent"),
            latitude = Header("cf-iplatitude"),
            longitude = Header("cf-iplongitude"),
            timezone = Header("cf-timezone"),
            is_eu = Header("x-edge-is-eu"),
            asn = Header("x-edge-asn"),
            tls_version = Header("x-edge-tls-version"),
            tls_cipher = Header("x-edge-tls-cipher"),
            tls_ciphers_sha1 = Header("x-edge-tls-ciphers-sha1"),
            tls_extensions_sha1 = Header("x-edge-tls-extensions-sha1"),
            tcp_rtt_ms = Header("x-edge-tcp-rtt"),
            quic_rtt_ms = Header("x-edge-quic-rtt"),
            edge_http_version = Header("x-edge-http-version"),
            edge_time = Header("x-edge-time"),
            bot_score = Header("x-edge-bot-score"),
            ja3 = Header("x-edge-ja3"),
            ja4 = Header("x-edge-ja4"),
            verified_bot = Header("x-edge-verified-bot"),
            verified_bot_category = Header("x-edge-verified-bot-category"),
        };
    }

    #endregion
}

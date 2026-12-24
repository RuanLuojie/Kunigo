using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Connections;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.WebUtilities;
using Microsoft.Extensions.Primitives;
using System.Text.Encodings.Web;
using Kunigo.Areas.Saas.Client;
using Kunigo.Areas.Saas.Service;
using Kunigo.Database;
using Kunigo.Security.Audit;
using Kunigo.Security.Block;
using Kunigo.Security.Door;
using Kunigo.Security.Grant;
using Kunigo.Security.Page;
using Kunigo.Security.Ticket;
using Kunigo.Vector;
using Kunigo.Extensions;

Console.OutputEncoding = Encoding.UTF8;

var builder = WebApplication.CreateBuilder(new WebApplicationOptions { Args = args, ContentRootPath = AppContext.BaseDirectory });

var database = new DatabaseSettings(builder.Configuration, "Kunigo", "kunigo", "web", 8);
if (database.Fault is { } fault)
{
    Console.WriteLine(fault);

    return 1;
}

var version = new DatabaseVersion(database, "shared", "kunigo");

builder.WebHost.Listen(builder.Configuration);

var opened = false;

builder.Logging
    .AddFilter("Microsoft.Extensions.Hosting.Internal.Host", level => opened && level >= LogLevel.Information)
    .AddFilter("Microsoft.Hosting.Lifetime", LogLevel.Warning)
    .AddFilter("Microsoft.AspNetCore", LogLevel.Warning)
    .AddFilter("Microsoft.AspNetCore.DataProtection", LogLevel.Error)
    .AddFilter("Microsoft.AspNetCore.Antiforgery", LogLevel.Information)
    .AddFilter("Microsoft.AspNetCore.Mvc.ViewFeatures", LogLevel.Information)
    .AddFilter("Microsoft.EntityFrameworkCore.Database.Command", LogLevel.Critical)
    .AddFilter("Microsoft.EntityFrameworkCore.Database.Transaction", LogLevel.Critical)
    .AddFilter("Microsoft.EntityFrameworkCore.Query", LogLevel.Critical)
    .AddFilter("Microsoft.EntityFrameworkCore.Update", LogLevel.Critical);

var error = "/error";

var letters = new Dictionary<string, string> { ["/start"] = "Start", ["/setup"] = "Setup", ["/not-me"] = "NotMe" };

builder.Services.Configure<RouteOptions>(options => options.ConstraintMap["segment"] = typeof(Segment));
builder.Services.AddSingleton<Segment>();

builder.Services
    .RouteModule()
    .GuardModule()
    .TicketModule(builder.Environment)
    .DatabaseModule(database)
    .StoreModule()
    .LogicModule()
    .ServiceModule(builder.Configuration)
    .OwnModule()
    .VectorModule(database, builder.Environment);

var securityHeaders = new Dictionary<string, string>
{
    ["X-Frame-Options"] = "SAMEORIGIN",
    ["Content-Security-Policy"] = PagePolicy.Text,
    ["X-Content-Type-Options"] = "nosniff",
    ["X-Robots-Tag"] = "noindex",
    ["Referrer-Policy"] = "strict-origin-when-cross-origin",
    ["Accept-CH"] = "Sec-CH-UA-Platform-Version, Sec-CH-UA-Model, Sec-CH-UA-Full-Version-List, Sec-CH-UA-Arch, Sec-CH-UA-Bitness, Sec-CH-Viewport-Width, Sec-CH-DPR, Sec-CH-Device-Memory, ECT, RTT, Downlink, Sec-CH-Prefers-Color-Scheme, Sec-CH-Prefers-Reduced-Motion",
};

var busy = $"""
    {WaitingRoom.Port(builder.Configuration)} 這個埠有別的程式在用，Kunigo 開不起來。
    把 settings/Kunigo/settings.json 裡 Site 的 Port 換成別的數字，再啟動一次。
    """;

try
{
    if (!await WaitingRoom.OpenAsync(database, version))
    {
        return 0;
    }
}
catch (IOException refused) when (refused.InnerException is AddressInUseException)
{
    Console.WriteLine(busy);

    return 1;
}

var app = builder.Build();

var segment = app.Services.GetRequiredService<Segment>();

var gate = $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound("Authorize")}";

using (var scope = app.Services.CreateScope())
{
    var door = scope.ServiceProvider.GetRequiredService<DoorService>();
    door.SaveLogin(gate);
    door.SaveNear(WaitingRoom.Near);
}

app.UseCookiePolicy(new CookiePolicyOptions { Secure = CookieSecurePolicy.SameAsRequest });

app.UseExceptionHandler(error);

app.Use(async (context, next) =>
{
    foreach (var header in securityHeaders)
    {
        context.Response.Headers[header.Key] = new StringValues(header.Value);
    }

    await next();
});

app.UseWaitingRoom(version);

app.UseMiddleware<DoorMiddleware>();

app.UseHsts();

app.UseRouting();

app.UseMiddleware<AuditMiddleware>();

app.UseMiddleware<BlockMiddleware>();

app.UseMiddleware<AddressMiddleware>();

app.UseStatusCodePagesWithReExecute(error + "/{0}");

app.Use((context, next) =>
{
    context.Features.Get<IStatusCodePagesFeature>()!.Enabled = context.Request.Headers.Accept.ToString().Contains("text/html");

    return next();
});

app.UseAuthentication();

app.UseWhen(context => !new[] { gate, error, ConnectClient.Back }.Concat(letters.Keys).Any(path => context.Request.Path.StartsWithSegments(path)), branch => branch.UseMiddleware<GrantMiddleware>(gate));

app.MapStaticAssets();

app.MapControllerRoute(
        name: "areas",
        pattern: "{area:exists:segment}/{controller:segment}/{action:segment=Index}/{id?}")
    .WithStaticAssets();

app.MapControllerRoute(
    name: "design-site",
    pattern: "{area:exists:segment}/{controller:segment}/{action:segment}/{id}/{no:int}/{**path}");

var home = $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound("Home")}/{segment.TransformOutbound("Index")}";
app.MapGet("/", (HttpContext context, GrantService grant, SiteStyleService style) =>
{
    if (style.LoadStyle().is_listed == true)
    {
        context.Response.Headers.Remove("X-Robots-Tag");
    }

    return Results.Redirect(grant.LoadGrantList().FirstOrDefault(row => row.type == "home") is { } first
        ? $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound(first.controller)}/{segment.TransformOutbound(first.action)}"
        : context.User.AccountId() == 0 ? gate : home);
});

foreach (var (path, action) in letters)
{
    app.MapGet(path, (HttpContext context) => Results.Redirect($"{gate}/{segment.TransformOutbound(action)}{context.Request.QueryString}"));
}

// 從外部服務回來：外面的網站帶回來的那一次瀏覽器不帶登入票，先回一頁由站台自己轉到監控台的設定，轉過去那一次才帶
var settings = $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound("Watch")}";
app.MapGet(ConnectClient.Back + "/{service}", (HttpContext context, SiteStyleService style) =>
{
    var target = HtmlEncoder.Default.Encode($"{settings}{context.Request.QueryString}#set");
    context.Response.Headers.CacheControl = "no-store";

    return Results.Content($"<!doctype html><html lang=\"zh-Hant\"><head><meta charset=\"utf-8\"><meta name=\"referrer\" content=\"no-referrer\"><meta http-equiv=\"refresh\" content=\"0;url={target}\"><title>回到設定 - {HtmlEncoder.Default.Encode(style.LoadStyle().title!)}</title></head><body><a href=\"{target}\">回到設定</a></body></html>", "text/html; charset=utf-8");
});

try
{
    await app.StartAsync();
    opened = true;
}
catch (IOException refused) when (refused.InnerException is AddressInUseException)
{
    Console.WriteLine(busy);

    return 1;
}

using (var scope = app.Services.CreateScope())
{
    var port = WaitingRoom.Port(builder.Configuration);
    var start = scope.ServiceProvider.GetRequiredService<AccessStore>().QueryItems("start", null).FirstOrDefault(row => row.active == true);

    Console.WriteLine(start is null
        ? $"Kunigo 開好了：http://localhost:{port}"
        : $"""
            Kunigo 開好了。第一次使用，用下面其中一個網址打開，建立公司和第一位管理員：
            在這台電腦上：http://localhost:{port}/start?code={start.code}
            接好網域的：https://<你的網域>/start?code={start.code}
            """);
}

await app.WaitForShutdownAsync();

return 0;

/// <summary>網址段落：讓區域、控制器、動作在網址列上不直接露出名字，大小寫不同算同一個</summary>
public sealed class Segment(SiteKeyStore keys) : IOutboundParameterTransformer
{
    /// <summary>網址金鑰：算網址段落用的金鑰</summary>
    private readonly byte[] secret = Encoding.UTF8.GetBytes(keys.QueryItem("route").First().content!);

    /// <summary>段落長度：網址上一段留幾個字元</summary>
    private const int Length = 10;

    /// <summary>換成網址段落：把名字換成網址上的那一段</summary>
    public string? TransformOutbound(object? value) =>
        value == null ? null : WebEncoders.Base64UrlEncode(HMACSHA256.HashData(secret, Encoding.UTF8.GetBytes(Convert.ToString(value)!.ToLowerInvariant())))[..Length];
}

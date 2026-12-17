using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.WebUtilities;
using Microsoft.Extensions.Primitives;
using Kunigo.Security.Audit;
using Kunigo.Security.Block;
using Kunigo.Security.Grant;
using Kunigo.Security.Ticket;
using Kunigo.Vector;
using Kunigo.Extensions;

var builder = WebApplication.CreateBuilder(args);

builder.WebHost.ConfigureKestrel(options => options.AddServerHeader = false);

// 網址各段經 Segment 轉換，與 Url.Action 產出一致：首頁轉址用
var segment = new Segment(builder.Configuration);

// 登入：全站唯一的入口是登入頁（AuthorizeController 的 Index）；位址照慣例路由，各段經 Segment 轉換
var gate = $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound("Authorize")}";

// 錯誤頁：畫面或請求出錯時轉到這裡（ErrorController），還沒登入也要看得到
var error = "/error";

// 信裡的連結：資料庫寫信時不知道各段轉換後的位址，信裡用固定的位址，打開時轉到那一頁（設定密碼、登出所有裝置），還沒登入也要看得到
var letters = new Dictionary<string, string> { ["/setup"] = "Setup", ["/not-me"] = "NotMe" };

// 慣例路由上 :segment 的各段經 Segment 轉換
builder.Services.Configure<RouteOptions>(options => options.ConstraintMap["segment"] = typeof(Segment));

// 注入（Extensions/ServiceExtensions.cs）：功能頁、防禦（Security/）、向量（Vector/）
builder.Services
    .RouteModule()
    .GuardModule(builder.Configuration)
    .TicketModule(builder.Configuration, builder.Environment)       // 認人：票根加這一次的 IP 對到算數的票；登出、登出所有裝置、密碼更換、帳號停用即無效
    .DatabaseModule(builder.Configuration)
    .StoreModule()
    .LogicModule()
    .ServiceModule(builder.Configuration)
    .HelpModule(builder.Environment)
    .VectorModule(builder.Configuration, builder.Environment);

var securityHeaders = builder.Configuration.GetSection("Security:ResponseHeaders")
    .GetChildren()
    .ToDictionary(header => header.Key, header => Convert.ToString(header.Value)!);

var app = builder.Build();

app.UseForwardedHeaders();

app.UseExceptionHandler(error);

app.UseHsts();

app.UseHttpsRedirection();

// 安全標頭（Security:ResponseHeaders）
app.Use(async (context, next) =>
{
    foreach (var header in securityHeaders)
    {
        context.Response.Headers[header.Key] = new StringValues(header.Value);
    }

    await next();
});

app.UseRouting();

// 防禦：先記錄，再擋（封鎖名單、看請求內容的偵測規則），再認人，再決定能不能進（授權）；
// 認人：每個請求拿票根 Cookie 加這一次的 IP 對票；
// 授權：登入這個主題（登入頁、每一步、登出所有裝置）與錯誤頁誰都進得來
app.UseMiddleware<AuditMiddleware>();

app.UseMiddleware<BlockMiddleware>();

app.UseAuthentication();

app.UseWhen(context => !new[] { gate, error }.Concat(letters.Keys).Any(path => context.Request.Path.StartsWithSegments(path)), branch => branch.UseMiddleware<GrantMiddleware>(gate));

// 靜態檔：不經授權
app.MapStaticAssets();

// 慣例路由：各段經 Segment 轉換
app.MapControllerRoute(
        name: "areas",
        pattern: "{area:exists:segment}/{controller:segment}/{action:segment=Index}/{id?}")
    .WithStaticAssets();

// 樣品的檔：誰在看的代號、第幾版、樣品裡的路徑；樣品自己寫的相對連結照這個網址找得到下一個檔
app.MapControllerRoute(
    name: "design-site",
    pattern: "{area:exists:segment}/{controller:segment}/{action:segment}/{id}/{no:int}/{**path}");

// 首頁：轉到資料庫算好的首頁（vw_grant 的 is_home）；一頁都沒有時，登入了轉到只有外框的首頁，沒登入轉登入頁
var home = $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound("Home")}/{segment.TransformOutbound("Index")}";
app.MapGet("/", (HttpContext context, GrantService grant) =>
    Results.Redirect(GrantLogic.Home(grant.LoadGrantList(context.User.AccountId()))
        .Select(row => $"/{segment.TransformOutbound("Saas")}/{segment.TransformOutbound(row.controller)}/{segment.TransformOutbound(row.action)}")
        .DefaultIfEmpty(new[] { home, gate }[context.User.AccountId() == 0 ? 1 : 0])
        .First()));

// 信裡的固定位址：帶著原本的查詢字串轉到那一頁
foreach (var (path, action) in letters)
{
    app.MapGet(path, (HttpContext context) => Results.Redirect($"{gate}/{segment.TransformOutbound(action)}{context.Request.QueryString}"));
}

app.Run();

/// <summary>一個區域、控制器或動作在網址列上叫什麼：由它的名字推導出來的一段</summary>
/// <remarks>
/// 產連結與路由比對走同一個函式，因此不需要一張要跟著維護的對照表。
/// 金鑰取自設定 Route:Secret，屬於這個部署，兩個部署不共用位址。
/// 慣例路由經 RouteOptions.ConstraintMap 由 DI 建立它，所以建構子收設定。
/// </remarks>
public sealed class Segment(IConfiguration configuration) : IOutboundParameterTransformer
{
    /// <summary>金鑰：建立時從設定 Route:Secret 讀一次</summary>
    private readonly byte[] secret = Encoding.UTF8.GetBytes(configuration["Route:Secret"]!);

    /// <summary>一段保留幾個字元</summary>
    private const int Length = 10;

    /// <summary>名字換成那一段；沒有名字就沒有那一段</summary>
    /// <param name="value">區域、控制器或動作的名字</param>
    public string? TransformOutbound(object? value) =>
        new[] { value }
            .OfType<object>()
            .Select(one => WebEncoders.Base64UrlEncode(HMACSHA256.HashData(
                secret,
                Encoding.UTF8.GetBytes(Convert.ToString(one)!)))[..Length])
            .DefaultIfEmpty(null)
            .First();
}

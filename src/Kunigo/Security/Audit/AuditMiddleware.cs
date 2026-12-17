using Kunigo.Extensions;
using System.Diagnostics;
using Microsoft.AspNetCore.Http.Features;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Audit;

/// <summary>請求紀錄：每次請求一列（type＝request），照實記下事實；是哪一種請求由資料庫算</summary>
/// <remarks>不記請求內文、cookie 的值；送來的每一項照原樣（偵測規則看它）。登入者 AD：登入身分（Security/Ticket）；被擋的理由：BlockMiddleware 放在 Items。</remarks>
public class AuditMiddleware(RequestDelegate next)
{
    /// <summary>Items 裡放被擋理由的鍵（BlockMiddleware 寫）</summary>
    public const string BlockedBy = "blocked_by";

    /// <summary>請求結束後寫入</summary>
    /// <param name="context">本次請求</param>
    /// <param name="sev">事件紀錄</param>
    public async Task InvokeAsync(HttpContext context, AuditService sev)
    {
        var watch = Stopwatch.StartNew();

        // 數站台回了幾個位元組：回應的出口換成會數的那一個
        var body = context.Features.GetRequiredFeature<IHttpResponseBodyFeature>();
        var counter = new CountingStream(body.Stream);
        context.Features.Set<IHttpResponseBodyFeature>(new StreamResponseBodyFeature(counter, body));

        await next(context);

        await sev.LoadAccessLoggedAsync(
            context.Visit(),
            context.Response.StatusCode,
            context.Response.ContentType,
            counter.Written,
            context.GetEndpoint()?.DisplayName,
            context.Items[BlockedBy] as string,
            context.Response.Headers.Location.ToString(),
            context.TraceIdentifier,
            watch.Elapsed,
            context.User.EmployeeNo(),
            context.RequestAborted);
    }
}

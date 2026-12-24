using Kunigo.Extensions;
using System.Diagnostics;
using Microsoft.AspNetCore.Http.Features;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Audit;

/// <summary>請求紀錄：讓監控台看得到每一次請求</summary>
public class AuditMiddleware(RequestDelegate next)
{
    /// <summary>記下請求：處理之前先把送來的全部讀好，請求結束後寫進事件紀錄</summary>
    public async Task InvokeAsync(HttpContext context, AuditService sev)
    {
        var watch = Stopwatch.StartNew();

        var body = context.Features.GetRequiredFeature<IHttpResponseBodyFeature>();
        var counter = new CountingStream(body.Stream);
        context.Features.Set<IHttpResponseBodyFeature>(new StreamResponseBodyFeature(counter, body));

        var visit = await context.ReadVisitAsync();

        await next(context);

        visit.employee_no = context.User.EmployeeNo();
        visit.status_code = context.Response.StatusCode;
        visit.response_type = context.Response.ContentType;
        visit.response_length = counter.Written;
        visit.redirect_to = context.Response.Headers.Location;
        visit.duration_ms = Math.Round((decimal)watch.Elapsed.TotalMilliseconds, 2);
        sev.LoadAccessLogged(visit);
    }
}

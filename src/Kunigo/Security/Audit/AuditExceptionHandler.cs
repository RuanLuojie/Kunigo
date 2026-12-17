using Microsoft.AspNetCore.Diagnostics;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Audit;

/// <summary>例外紀錄：未處理的例外一列（type＝error）</summary>
/// <remarks>回 false：回應交由 ProblemDetails。</remarks>
public sealed class AuditExceptionHandler : IExceptionHandler
{
    /// <summary>寫入例外紀錄</summary>
    /// <param name="context">本次請求</param>
    /// <param name="error">例外</param>
    /// <param name="cancellationToken">取消</param>
    public async ValueTask<bool> TryHandleAsync(HttpContext context, Exception error, CancellationToken cancellationToken)
    {
        // 處理器為單一實體；事件紀錄屬於本次請求，於此取得
        var sev = context.RequestServices.GetRequiredService<AuditService>();

        await sev.LoadErrorLoggedAsync(
            context.Request.Path + context.Request.QueryString,
            context.TraceIdentifier,
            context.Request.Method,
            context.Response.StatusCode,
            context.Connection.RemoteIpAddress,
            error,
            context.User.EmployeeNo(),
            cancellationToken);

        return false;
    }
}

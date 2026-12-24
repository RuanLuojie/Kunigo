using Microsoft.AspNetCore.Diagnostics;
using Kunigo.Security.Ticket;
using Models.Shared;

namespace Kunigo.Security.Audit;

/// <summary>例外紀錄：讓監控台看得到每一次沒處理的錯</summary>
public sealed class AuditExceptionHandler : IExceptionHandler
{
    /// <summary>記下例外：把這次的錯寫進事件紀錄</summary>
    public ValueTask<bool> TryHandleAsync(HttpContext context, Exception error, CancellationToken cancellationToken)
    {
        var sev = context.RequestServices.GetRequiredService<AuditService>();

        sev.LoadErrorLogged(new event_log { employee_no = context.User.EmployeeNo(), status_code = context.Response.StatusCode }, error);

        return ValueTask.FromResult(false);
    }
}

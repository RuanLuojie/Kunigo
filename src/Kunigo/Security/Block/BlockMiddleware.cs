using Kunigo.Extensions;

namespace Kunigo.Security.Block;

/// <summary>封鎖檢查：擋下在封鎖名單上或中了偵測規則的請求</summary>
public class BlockMiddleware(RequestDelegate next)
{
    /// <summary>檢查請求：每個請求進站前先看要不要擋</summary>
    public Task InvokeAsync(HttpContext context, BlockService sev)
    {
        var reasons = sev.LoadBlockedList(context.Visit());

        if (reasons.Count == 0)
        {
            return next(context);
        }

        context.Visit().blocked_by = string.Join("、", reasons);

        return Results.StatusCode(StatusCodes.Status403Forbidden).ExecuteAsync(context);
    }
}

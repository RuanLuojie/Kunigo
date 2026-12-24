using Microsoft.AspNetCore.WebUtilities;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Grant;

/// <summary>擋網址：每個請求問資料庫他能不能進這個網址（asset_registry.can_enter）</summary>
public class GrantMiddleware(RequestDelegate next, string gate)
{
    /// <summary>能進就交給下一層；不能進：未登入帶去登入頁，登入了回 403</summary>
    public async Task InvokeAsync(HttpContext context, GrantService sev)
    {
        if (sev.LoadEntry(Convert.ToString(context.GetRouteValue("controller")), Convert.ToString(context.GetRouteValue("action"))))
        {
            await next(context);
        }
        else if (context.User.AccountId() == 0)
        {
            context.Response.Redirect(QueryHelpers.AddQueryString(gate, "ReturnUrl", context.Request.PathBase + context.Request.Path + context.Request.QueryString));
        }
        else
        {
            context.Response.StatusCode = StatusCodes.Status403Forbidden;
        }
    }
}

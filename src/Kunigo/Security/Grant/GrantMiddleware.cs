using Microsoft.AspNetCore.WebUtilities;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Grant;

/// <summary>每個請求問資料庫能不能進（asset_registry.can_enter）</summary>
/// <param name="next">下一層</param>
/// <param name="gate">登入頁位址</param>
public class GrantMiddleware(RequestDelegate next, string gate)
{
    /// <summary>能進就交給下一層；不能進：未登入帶去登入頁，登入了回 403</summary>
    /// <param name="context">本次請求</param>
    /// <param name="sev">授權查詢</param>
    public async Task InvokeAsync(HttpContext context, GrantService sev)
    {
        // 這個網址：控制器、動作
        var controller = Convert.ToString(context.GetRouteValue("controller"));
        var action = Convert.ToString(context.GetRouteValue("action"));
        var accountId = context.User.AccountId();

        // 能不能進：資料庫答
        var denied = !sev.LoadEntry(accountId, controller, action);

        // 不能進的回應：未登入帶去登入頁、登入了回 403
        var responses = new[]
            {
                (on: denied && accountId == 0, run: (Action)(() =>
                    context.Response.Redirect(QueryHelpers.AddQueryString(gate, "ReturnUrl", context.Request.PathBase + context.Request.Path + context.Request.QueryString)))),
                (on: denied && accountId != 0, run: () => context.Response.StatusCode = StatusCodes.Status403Forbidden),
            }
            .Where(one => one.on)
            .ToList();

        responses.ForEach(one => one.run());

        await Task.WhenAll(new[] { denied }.Where(one => !one).Select(_ => next(context)));
    }
}

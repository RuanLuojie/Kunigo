using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Grant;

/// <summary>按鈕的授權：送來的動作裡有一顆不能按的就不做，回原因</summary>
/// <remarks>能不能進網址由 GrantMiddleware 擋；按了哪幾顆在送來的內容裡，要等內容讀好才知道，所以擋在這裡。</remarks>
public class GrantFilter(GrantService sev) : IActionFilter
{
    /// <summary>動作做之前：送來的內容裡有不能按的按鈕就回原因</summary>
    /// <param name="context">這一個動作和送來的內容</param>
    public void OnActionExecuting(ActionExecutingContext context) =>
        context.ActionArguments.Values.OfType<IPressed>()
            .Where(one =>
            {
                var page = $"{context.RouteData.Values["controller"]}/{one.Page}";
                var denied = GrantLogic.Denied(sev.LoadGrantList(context.HttpContext.User.AccountId()), page);
                return one.Keys.Any(key => denied.Contains(GrantLogic.Button(page, key)));
            })
            .ToList()
            .ForEach(_ => context.Result = new JsonResult(new { kind = "error", message = "你沒有這個動作的權限" }));

    /// <summary>動作做完之後：沒有要做的</summary>
    /// <param name="context">這一個動作</param>
    public void OnActionExecuted(ActionExecutedContext context)
    {
    }
}

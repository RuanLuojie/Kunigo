using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Kunigo.Extensions;

namespace Kunigo.Security.Grant;

/// <summary>按鈕的授權：送來的動作裡有一顆不能按的就不做，回原因</summary>
public class GrantFilter(GrantService sev) : IActionFilter
{
    /// <summary>動作做之前：按的是那個動作的名字，停用看送來的是哪一種，送來好幾列的另外看每一列是新增還是修改；有不能按的就回原因</summary>
    public void OnActionExecuting(ActionExecutingContext context)
    {
        var sent = context.ActionArguments.AsReadOnly();
        var rows = sent.GetValueOrDefault("rows") as IEnumerable<object> ?? [];
        var keys = rows.Select(row => row.GetType().GetProperty("id")!.GetValue(row) is null or 0 or 0L or "" or "0" ? "add" : "edit")
            .Append(sent.GetValueOrDefault("stop") as string ?? Convert.ToString(context.RouteData.Values["action"])!.ToLowerInvariant());

        if (sev.LoadRefused(Convert.ToString(context.RouteData.Values["controller"]), sent.GetValueOrDefault("kind") as string, keys))
        {
            const string Reason = "你沒有這個動作的權限";
            context.Result = new JsonResult(new { kind = "error", message = Reason });
            context.HttpContext.Visit().result = "failed";
            context.HttpContext.Visit().reason = Reason;
        }
    }

    /// <summary>動作做完之後：沒有要做的</summary>
    public void OnActionExecuted(ActionExecutedContext context)
    {
    }
}

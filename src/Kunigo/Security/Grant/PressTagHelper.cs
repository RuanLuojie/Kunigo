using Microsoft.AspNetCore.Razor.TagHelpers;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Grant;

/// <summary>依 data-may 移除他不能按的按鈕（含子元素）：值是那顆按鈕的代號</summary>
/// <remarks>是哪一個畫面照這一次請求的控制器和動作。</remarks>
[HtmlTargetElement("*", Attributes = "data-may")]
public class PressTagHelper(GrantService sev, IHttpContextAccessor http) : TagHelper
{
    /// <summary>不能按時不輸出</summary>
    /// <param name="context">元素屬性</param>
    /// <param name="output">輸出內容</param>
    public override void Process(TagHelperContext context, TagHelperOutput output)
    {
        var request = http.HttpContext!;
        var denied = sev.LoadDeniedList(request.User.AccountId(), Convert.ToString(request.GetRouteValue("controller")), Convert.ToString(request.GetRouteValue("action")));

        denied.Where(key => key == Convert.ToString(context.AllAttributes["data-may"].Value)).Take(1).ToList().ForEach(_ => output.SuppressOutput());
    }
}

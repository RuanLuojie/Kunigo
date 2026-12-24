using Microsoft.AspNetCore.Razor.TagHelpers;

namespace Kunigo.Security.Grant;

/// <summary>依 data-may 移除他不能按的按鈕（含子元素）：值是那顆按鈕的代號</summary>
[HtmlTargetElement("*", Attributes = "data-may")]
public class PressTagHelper(GrantService sev, IHttpContextAccessor http) : TagHelper
{
    /// <summary>畫不畫：他不能按的按鈕不輸出</summary>
    public override void Process(TagHelperContext context, TagHelperOutput output)
    {
        var request = http.HttpContext!;
        var denied = sev.LoadDeniedList(Convert.ToString(request.GetRouteValue("controller")), Convert.ToString(request.GetRouteValue("action")));

        if (denied.Contains(Convert.ToString(context.AllAttributes["data-may"].Value)!))
        {
            output.SuppressOutput();
        }
    }
}

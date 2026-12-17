using Microsoft.AspNetCore.Razor.TagHelpers;
using Kunigo.Security.Ticket;

namespace Kunigo.Security.Grant;

/// <summary>依 data-asset 移除無授權的元素（含子元素）</summary>
/// <remarks>未登記的代碼照常輸出。</remarks>
[HtmlTargetElement("*", Attributes = "data-asset")]
public class GrantTagHelper(GrantService sev, IHttpContextAccessor http) : TagHelper
{
    /// <summary>代碼無授權時不輸出</summary>
    /// <param name="context">元素屬性</param>
    /// <param name="output">輸出內容</param>
    public override void Process(TagHelperContext context, TagHelperOutput output) =>
        new[] { GrantLogic.Hidden(sev.LoadGrantList(http.HttpContext!.User.AccountId()), Convert.ToString(context.AllAttributes["data-asset"].Value)) }
            .Where(hidden => hidden)
            .ToList()
            .ForEach(_ => output.SuppressOutput());
}

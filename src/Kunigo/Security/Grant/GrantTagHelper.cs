using Microsoft.AspNetCore.Razor.TagHelpers;

namespace Kunigo.Security.Grant;

/// <summary>藏起無授權的元素：data-asset 的功能他沒有授權，元素和裡面的東西都不畫</summary>
[HtmlTargetElement("*", Attributes = "data-asset")]
public class GrantTagHelper(GrantService sev) : TagHelper
{
    /// <summary>畫不畫：代碼無授權時不輸出</summary>
    public override void Process(TagHelperContext context, TagHelperOutput output) =>
        new[] { sev.LoadHidden(Convert.ToString(context.AllAttributes["data-asset"].Value)) }
            .Where(hidden => hidden)
            .ToList()
            .ForEach(_ => output.SuppressOutput());
}

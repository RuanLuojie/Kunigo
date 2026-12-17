namespace Kunigo.Security.Grant;

/// <summary>畫面按了按鈕送來的：GrantFilter 照它問能不能按</summary>
public interface IPressed
{
    /// <summary>哪一頁的動作名字（例：組織與人員是 People、Roles、Depts）；那一支控制器只有一頁的是 Index</summary>
    string Page { get; }

    /// <summary>按了哪幾顆：送來的每一個動作（新增是 add，修改是 edit）</summary>
    IEnumerable<string> Keys { get; }
}

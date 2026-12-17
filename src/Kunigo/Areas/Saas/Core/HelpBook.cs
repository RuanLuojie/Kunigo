using System.Text.Json;

namespace Kunigo.Areas.Saas.Core;

/// <summary>使用說明的整份文件：分組和文章，照文件目錄的順序</summary>
/// <remarks>內容在 Docs/help.json，啟動時讀一次，改了要重啟才生效。文章的順序就是文件目錄和上一篇、下一篇的順序；有 parent 的文章排在它的上層後面。</remarks>
public class HelpBook
{
    /// <summary>分組，照文件目錄的順序</summary>
    public List<HelpGroup> groups { get; set; } = [];

    /// <summary>文章，照文件目錄的順序</summary>
    public List<HelpArticle> articles { get; set; } = [];

    /// <summary>讀整份文件</summary>
    /// <param name="path">help.json 的完整路徑</param>
    public static HelpBook Load(string path) =>
        JsonSerializer.Deserialize<HelpBook>(File.ReadAllText(path))!;
}

/// <summary>文件目錄的一個分組（例：開始使用）</summary>
public class HelpGroup
{
    /// <summary>代碼，文章用它指到這一組</summary>
    public string key { get; set; } = "";

    /// <summary>目錄和麵包屑上的名稱</summary>
    public string title { get; set; } = "";
}

/// <summary>一篇文章：一個功能怎麼操作</summary>
public class HelpArticle
{
    /// <summary>代碼，也是網址最後一段</summary>
    public string key { get; set; } = "";

    /// <summary>所在分組的代碼</summary>
    public string group { get; set; } = "";

    /// <summary>上層文章的代碼；在分組底下第一層的是空的</summary>
    public string? parent { get; set; }

    /// <summary>要有哪個功能（功能目錄裡的代號）的授權才看得到；每個人都看得到的是空的</summary>
    public string? need { get; set; }

    /// <summary>大標題</summary>
    public string title { get; set; } = "";

    /// <summary>大標題下面那一段：這個功能做什麼</summary>
    public string summary { get; set; } = "";

    /// <summary>每一節，照文章裡的順序</summary>
    public List<HelpSection> sections { get; set; } = [];
}

/// <summary>文章的一節：一個小標題和底下的內容</summary>
public class HelpSection
{
    /// <summary>錨點，「這篇文章」點了捲到這裡</summary>
    public string id { get; set; } = "";

    /// <summary>小標題</summary>
    public string title { get; set; } = "";

    /// <summary>內容，照順序</summary>
    public List<HelpBlock> blocks { get; set; } = [];
}

/// <summary>一節裡的一塊內容</summary>
/// <remarks>type：p 一段字、steps 編號步驟、list 項目、table 表格、note 提醒；畫面照 type 用同名的部分視圖畫。</remarks>
public class HelpBlock
{
    /// <summary>哪一種內容</summary>
    public string type { get; set; } = "";

    /// <summary>[p, note] 那一段字</summary>
    public string? text { get; set; }

    /// <summary>[steps, list] 每一步、每一項</summary>
    public List<string>? items { get; set; }

    /// <summary>[table] 標題列</summary>
    public List<string>? head { get; set; }

    /// <summary>[table] 每一列</summary>
    public List<List<string>>? rows { get; set; }
}

/// <summary>使用說明一頁要的東西：整份文件、他看得到的文章、現在這一篇</summary>
/// <param name="book">整份文件</param>
/// <param name="visible">他看得到的文章，照文件目錄的順序</param>
/// <param name="current">現在這一篇</param>
public record HelpPage(HelpBook book, List<HelpArticle> visible, HelpArticle current);

namespace Kunigo.Database;

/// <summary>程式還不能做事的原因：讓架站的人知道發生什麼、怎麼辦</summary>
public class Fault
{
    /// <summary>發生什麼：一句話</summary>
    public string title { get; set; } = string.Empty;

    /// <summary>原因：是哪裡不對</summary>
    public string reason { get; set; } = string.Empty;

    /// <summary>怎麼辦：架站的人要做的事</summary>
    public string remedy { get; set; } = string.Empty;

    /// <summary>指令：要照打的那一行；沒有的是空的</summary>
    public string? command { get; set; }

    /// <summary>印在視窗上的字：每一項一行</summary>
    public override string ToString() =>
        string.Join(Environment.NewLine, new[] { title, reason, remedy, command }.Where(one => !string.IsNullOrEmpty(one)));
}

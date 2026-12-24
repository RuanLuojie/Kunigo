using System.Security.Cryptography;
using System.Text;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>收信程式：Kunigo.EdgeJob 放上 Cloudflare 的 Email Worker（Inbox/worker.js）</summary>
public static class Script
{
    /// <summary>存信的地方：Workers KV 的名字</summary>
    public const string Namespace = "kunigo-mail";

    /// <summary>原始碼：收信程式的原始碼，換行一律 \n</summary>
    public static readonly string Text;

    /// <summary>版本代號：原始碼的 SHA-256 前 16 個字，讓 vw_address 知道這一版放上去了沒</summary>
    public static readonly string Version;

    /// <summary>讀原始碼：讀包在程式裡的 worker.js</summary>
    static Script()
    {
        using var stream = typeof(Script).Assembly.GetManifestResourceStream("worker.js")
            ?? throw new InvalidOperationException("程式裡沒有包 Inbox/worker.js");
        using var reader = new StreamReader(stream, Encoding.UTF8);

        Text = reader.ReadToEnd().Replace("\r\n", "\n");
        Version = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(Text)))[..16];
    }
}

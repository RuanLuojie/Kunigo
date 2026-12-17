using System.Security.Cryptography;
using System.Text;

namespace Kunigo.EdgeJob.Inbox;

/// <summary>收信程式（Cloudflare Email Worker）：Kunigo.EdgeJob 帶著它的原始碼（Inbox/worker.js），放上 Cloudflare</summary>
public static class Script
{
    /// <summary>存信的地方（Workers KV）的名字</summary>
    public const string Namespace = "kunigo-mail";

    /// <summary>收信程式的原始碼；換行一律 \n，在哪一種系統建置出來的都一樣</summary>
    public static readonly string Text = Read();

    /// <summary>這一版的代號：原始碼的 SHA-256 前 16 個字；每一次開連線寫進連線設定 app.script，vw_address 照它知道這一版放上去了沒</summary>
    public static readonly string Version = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(Text)))[..16];

    /// <summary>讀包在程式裡的 worker.js</summary>
    private static string Read()
    {
        using var stream = typeof(Script).Assembly.GetManifestResourceStream("worker.js")
            ?? throw new InvalidOperationException("程式裡沒有包 Inbox/worker.js");
        using var reader = new StreamReader(stream, Encoding.UTF8);

        return reader.ReadToEnd().Replace("\r\n", "\n");
    }
}

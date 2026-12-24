using Kunigo.EdgeJob.Connection;

namespace Kunigo.EdgeJob.Firewall;

/// <summary>沒放成：Cloudflare 不接受、連不上，帶著它回的</summary>
public class RefusedException(Reply reply) : Exception(string.Concat(reply.json?["errors"]?[0]?["message"] ?? reply.json?["result"]?["error"] ?? reply.error ?? $"HTTP {reply.status_code}"))
{
    /// <summary>回覆：Cloudflare 回的那一次</summary>
    public Reply Reply => reply;

    /// <summary>結果：對方說不行是 refused；連不上、太忙、對方壞掉、對方還沒做完是 lost</summary>
    public string Outcome => reply.status_code is >= 200 and < 429 or > 429 and < 500 ? "refused" : "lost";
}

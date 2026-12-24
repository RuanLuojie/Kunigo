namespace Kunigo.Security.Door;

/// <summary>大門：每個請求進站前先認出訪客、認出他用的是 http 還是 https</summary>
public class DoorMiddleware(RequestDelegate next)
{
    /// <summary>那一組字：Kunigo 放在 Cloudflare 上的規則帶來的，對得上才信 Cloudflare 帶來的線索</summary>
    private const string Mark = "x-edge-mark";

    /// <summary>Cloudflare 帶來的線索：這兩種開頭的標頭</summary>
    private static readonly string[] Clues = ["cf-", "x-edge-"];

    /// <summary>進門：認出這一次請求的訪客，再往下走</summary>
    public Task InvokeAsync(HttpContext context, DoorService sev)
    {
        var request = context.Request;

        if (context.Features.Get<DoorLogic.Visitor>() is null)
        {
            var visitor = sev.LoadVisitor(request.Headers["X-Forwarded-For"], request.Headers[Mark]);
            var address = sev.LoadAddress(request.Host.Host);
            context.Features.Set(visitor);
            context.Features.Set(address);
            context.Connection.RemoteIpAddress = visitor.ip;
            request.Scheme = address.scheme;
            request.Headers.Remove(Mark);

            foreach (var name in request.Headers.Keys.Where(name => !visitor.by_cloudflare && Clues.Any(clue => name.StartsWith(clue, StringComparison.OrdinalIgnoreCase))).ToList())
            {
                request.Headers.Remove(name);
            }
        }

        return next(context);
    }
}

using Kunigo.Extensions;
using Kunigo.Security.Audit;

namespace Kunigo.Security.Block;

/// <summary>封鎖檢查：每個請求先比對封鎖名單和看請求內容的偵測規則，符合回 403，不再往下</summary>
/// <remarks>Middleware 涵蓋全部位址：網頁、OAuth、/mcp、首頁轉址、靜態檔。名單整份快取（BlockStore）；送來的每一項照原樣（沒解開編碼）。被擋的理由放在 Items，請求紀錄記進 blocked_by。</remarks>
public class BlockMiddleware(RequestDelegate next)
{
    /// <summary>符合封鎖名單或中了要擋的偵測規則回 403；都沒有交給下一層</summary>
    /// <param name="context">本次請求</param>
    /// <param name="sev">封鎖查詢</param>
    public Task InvokeAsync(HttpContext context, BlockService sev)
    {
        var reasons = sev.LoadBlockedList(context.Visit());

        // 被擋的理由交給請求紀錄
        context.Items[AuditMiddleware.BlockedBy] = new[] { string.Join("、", reasons) }.Where(one => one.Length > 0).FirstOrDefault();

        return reasons
            .Select(_ => (RequestDelegate)(one => Results.StatusCode(StatusCodes.Status403Forbidden).ExecuteAsync(one)))
            .DefaultIfEmpty(next)
            .First()(context);
    }
}

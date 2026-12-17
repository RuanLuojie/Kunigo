using System.Net;
using Models.Event;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄：請求、例外寫入 event_log（登入由資料庫在寫進登入那一刻自己記）</summary>
public class AuditService(AuditStore store)
{
    #region 紀錄

    /// <summary>記錄一次請求</summary>
    /// <param name="visit">這次請求送來的每一項</param>
    /// <param name="statusCode">狀態碼</param>
    /// <param name="responseType">站台回的 Content-Type</param>
    /// <param name="responseLength">站台回了幾個位元組</param>
    /// <param name="endpoint">對到的功能（路由的名稱）</param>
    /// <param name="blockedBy">被哪幾條擋</param>
    /// <param name="redirectTo">轉址轉到哪裡</param>
    /// <param name="traceId">請求識別碼</param>
    /// <param name="elapsed">耗時</param>
    /// <param name="employeeNo">登入者 AD；未登入為空</param>
    /// <param name="cancellationToken">取消</param>
    public async Task<List<event_log>> LoadAccessLoggedAsync(AuditLogic.Visit visit, int statusCode, string? responseType, long responseLength, string? endpoint, string? blockedBy, string? redirectTo, string traceId, TimeSpan elapsed, string? employeeNo, CancellationToken cancellationToken)
    {
        var rows = AuditLogic.Access(visit, statusCode, responseType, responseLength, endpoint, blockedBy, redirectTo, traceId, elapsed, employeeNo);

        await store.InsertEventLogListAsync(rows, cancellationToken);

        return rows;
    }

    /// <summary>記錄一次未處理的例外</summary>
    /// <param name="path">路徑與查詢字串</param>
    /// <param name="traceId">請求識別碼</param>
    /// <param name="method">方法</param>
    /// <param name="statusCode">狀態碼</param>
    /// <param name="ipAddress">來源位址</param>
    /// <param name="error">例外</param>
    /// <param name="employeeNo">登入者 AD；未登入為空</param>
    /// <param name="cancellationToken">取消</param>
    public async Task<List<event_log>> LoadErrorLoggedAsync(string path, string traceId, string method, int statusCode, IPAddress? ipAddress, Exception error, string? employeeNo, CancellationToken cancellationToken)
    {
        var rows = AuditLogic.Error(path, traceId, method, statusCode, ipAddress, error, employeeNo);

        await store.InsertEventLogListAsync(rows, cancellationToken);

        return rows;
    }

    #endregion
}

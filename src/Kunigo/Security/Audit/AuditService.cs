using Models.Shared;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄傳遞：把請求和例外交給事件紀錄邏輯</summary>
public class AuditService(AuditLogic logic)
{
    #region 紀錄

    /// <summary>記下請求：讓監控台看得到這次請求</summary>
    public void LoadAccessLogged(event_log visit) =>
        logic.Access(visit);

    /// <summary>記下例外：讓監控台看得到這次的錯</summary>
    public void LoadErrorLogged(event_log row, Exception error) =>
        logic.Error(row, error);

    #endregion
}

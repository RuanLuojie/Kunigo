using System.Reflection;
using Models.Shared;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄邏輯：把每一次請求和例外記進事件紀錄</summary>
public class AuditLogic(AuditStore store)
{
    /// <summary>記下請求：讓監控台看得到這次請求的每一項事實</summary>
    public void Access(event_log visit)
    {
        visit.type = "request";
        store.InsertEventLogList([visit]);
    }

    /// <summary>記下例外：讓監控台看得到這次沒處理的錯</summary>
    public void Error(event_log row, Exception error)
    {
        row.type = "error";
        row.function_name = new[] { error.TargetSite }.OfType<MethodBase>().Select(site => site.DeclaringType + "." + site.Name).FirstOrDefault();
        row.message = error.Message;
        row.stack_trace = error.StackTrace;
        store.InsertEventLogList([row]);
    }
}

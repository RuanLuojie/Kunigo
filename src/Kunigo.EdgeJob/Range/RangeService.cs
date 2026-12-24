using Kunigo.Job;

namespace Kunigo.EdgeJob.Range;

/// <summary>IP 範圍：把入口的叫醒交給 RangeLogic</summary>
public class RangeService(RangeLogic logic)
{
    /// <summary>放進資料庫：把還沒放過的每一份換上</summary>
    public Task<Round> SaveRangeListAsync(CancellationToken stoppingToken) => logic.SaveRangeListAsync(stoppingToken);
}

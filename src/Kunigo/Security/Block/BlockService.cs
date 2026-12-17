using Kunigo.Security.Audit;

namespace Kunigo.Security.Block;

/// <summary>封鎖查詢</summary>
public class BlockService(BlockStore store)
{
    #region 封鎖

    /// <summary>本次請求符合的封鎖理由；不在名單上為零筆</summary>
    /// <param name="visit">這次請求送來的每一項</param>
    public List<string> LoadBlockedList(AuditLogic.Visit visit) =>
        BlockLogic.Blocked(store.QueryBlockList(), store.QueryMatchList(visit), visit);

    #endregion
}

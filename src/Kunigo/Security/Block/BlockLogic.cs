using Models.Shared;

namespace Kunigo.Security.Block;

/// <summary>封鎖邏輯：決定這次請求要不要擋</summary>
public class BlockLogic(BlockStore store)
{
    /// <summary>封鎖判斷：找出這次請求被擋的理由</summary>
    public List<string> Check(event_log visit) =>
        store.QueryStoppedList(visit);
}

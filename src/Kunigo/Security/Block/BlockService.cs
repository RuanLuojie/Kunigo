using Models.Shared;

namespace Kunigo.Security.Block;

/// <summary>封鎖傳遞：把這次請求交給封鎖邏輯</summary>
public class BlockService(BlockLogic logic)
{
    #region 封鎖

    /// <summary>封鎖理由：讓封鎖檢查知道這次請求要不要擋</summary>
    public List<string> LoadBlockedList(event_log visit) =>
        logic.Check(visit);

    #endregion
}

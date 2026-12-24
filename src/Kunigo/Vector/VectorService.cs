namespace Kunigo.Vector;

/// <summary>補向量傳遞：把一輪補向量交給補向量邏輯</summary>
public class VectorService(VectorLogic logic)
{
    /// <summary>補一輪：把待轉的文字轉成向量</summary>
    public int LoadEmbedded() =>
        logic.Embed();
}

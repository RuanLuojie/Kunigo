using Models.Kunigo;

namespace Kunigo.Vector;

/// <summary>補向量邏輯：讓新的、改過的文字都有向量</summary>
public class VectorLogic(VectorStore store, VectorEncoder encoder)
{
    /// <summary>補一輪：把待轉的文字轉成向量存起來</summary>
    public int Embed()
    {
        var rows = store.QueryItems();

        rows.ForEach(row => store.InsertEmbeddingList([new embedding
        {
            id = row.id ?? 0,
            source_table = row.source_table!,
            source_id = row.source_id!.Value,
            purpose = row.purpose!,
            text = row.text!,
            model = encoder.Model,
            vector = [.. encoder.Encode(row.purpose!, row.text!)],
        }]));

        return rows.Count;
    }
}

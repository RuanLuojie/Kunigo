using Microsoft.ML.OnnxRuntime;
using Microsoft.ML.OnnxRuntime.Tensors;
using Microsoft.ML.Tokenizers;
using Pgvector;

namespace Kunigo.Vector;

/// <summary>一段文字轉成向量；全站唯一呼叫模型的地方</summary>
/// <remarks>模型是 EmbeddingGemma 300M 的量化 ONNX（Vector/NOTICE），啟動時載入一次，全站共用一份；斷字與計算都在站台裡做，不連外部服務。
/// 斷字照 tokenizer_config：句首、句尾各加一個特殊符號；文字前面加的提示照模型說明（EmbeddingGemma model card 的 Prompt Instructions）。
/// classification 的向量互相比；查詢是拿 query 的向量比 document 的向量。</remarks>
public sealed class VectorEncoder : IDisposable
{
    /// <summary>用途對到模型說明寫的提示</summary>
    private static readonly Dictionary<string, string> Prompts = new()
    {
        ["classification"] = "task: classification | query: ",
        ["query"] = "task: search result | query: ",
        ["document"] = "title: none | text: ",
    };

    /// <summary>斷字</summary>
    private readonly Tokenizer tokenizer;

    /// <summary>模型</summary>
    private readonly InferenceSession session;

    /// <summary>載入模型</summary>
    /// <param name="folder">模型檔所在的資料夾</param>
    /// <param name="model">模型名稱，寫進 embedding.model</param>
    public VectorEncoder(string folder, string model)
    {
        using var vocabulary = File.OpenRead(Path.Combine(folder, "tokenizer.model"));
        tokenizer = SentencePieceTokenizer.Create(vocabulary, addBeginningOfSentence: true, addEndOfSentence: true);
        session = new InferenceSession(Path.Combine(folder, "model_quantized.onnx"));
        Model = model;
    }

    /// <summary>模型名稱：寫進 embedding.model；和存著的不同，那一列就要重轉</summary>
    public string Model { get; }

    /// <summary>文字轉成 768 維向量</summary>
    /// <param name="purpose">用途，決定前面加哪一段提示：classification 分類；query 查詢的那一句；document 被查的文件</param>
    /// <param name="text">原文</param>
    public Pgvector.Vector Encode(string purpose, string text)
    {
        // 斷字：提示加原文
        var ids = tokenizer.EncodeToIds(Prompts[purpose] + text).Select(id => (long)id).ToArray();

        // 計算：模型直接輸出整句的向量（sentence_embedding）
        using var result = session.Run(
        [
            NamedOnnxValue.CreateFromTensor("input_ids", new DenseTensor<long>(ids, [1, ids.Length])),
            NamedOnnxValue.CreateFromTensor("attention_mask", new DenseTensor<long>(Enumerable.Repeat(1L, ids.Length).ToArray(), [1, ids.Length])),
        ]);

        return new Pgvector.Vector(result.First(one => one.Name == "sentence_embedding").AsEnumerable<float>().ToArray());
    }

    /// <summary>釋放模型</summary>
    public void Dispose() => session.Dispose();
}

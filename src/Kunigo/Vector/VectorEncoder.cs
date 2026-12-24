using System.Runtime.InteropServices;
using Microsoft.ML.OnnxRuntime;
using Microsoft.ML.OnnxRuntime.Tensors;
using Microsoft.ML.Tokenizers;

namespace Kunigo.Vector;

/// <summary>向量轉換：讓搜尋能用意思找到文字</summary>
public sealed class VectorEncoder : IDisposable
{
    /// <summary>提示：每一種用途給模型的提示</summary>
    private static readonly Dictionary<string, string> Prompts = new()
    {
        ["classification"] = "task: classification | query: ",
        ["query"] = "task: search result | query: ",
        ["document"] = "title: none | text: ",
    };

    /// <summary>斷字器：把文字切成模型讀的片段</summary>
    private readonly Tokenizer tokenizer;

    /// <summary>模型：轉向量用的 ONNX 模型</summary>
    private readonly InferenceSession session;

    /// <summary>載入模型：站台啟動時把模型讀進來</summary>
    public VectorEncoder(string folder, string model)
    {
        if (!OperatingSystem.IsWindows())
        {
            SetNative("ORT_DISABLE_TELEMETRY", "1", 1);
        }

        using var vocabulary = File.OpenRead(Path.Combine(folder, "tokenizer.model"));
        tokenizer = SentencePieceTokenizer.Create(vocabulary, addBeginningOfSentence: true, addEndOfSentence: true);
        var environment = new EnvironmentCreationOptions { logId = "Kunigo", logLevel = OrtLoggingLevel.ORT_LOGGING_LEVEL_ERROR };
        OrtEnv.CreateInstanceWithOptions(ref environment).DisableTelemetryEvents();
        using var options = new Microsoft.ML.OnnxRuntime.SessionOptions { EnableCpuMemArena = false, EnableMemoryPattern = false };
        session = new InferenceSession(Path.Combine(folder, "model_quantized.onnx"), options);
        Model = model;
    }

    /// <summary>模型名稱：讓存著的向量知道是哪一版模型轉的</summary>
    public string Model { get; }

    /// <summary>不傳使用紀錄：搜尋模型的元件在 Linux 只認作業系統的環境變數</summary>
    [DllImport("libc", EntryPoint = "setenv")]
    private static extern int SetNative(string name, string value, int overwrite);

    /// <summary>轉成向量：把一段文字轉成 768 維向量</summary>
    public float[] Encode(string purpose, string text)
    {
        var ids = tokenizer.EncodeToIds(Prompts[purpose] + text).Select(id => (long)id).ToArray();

        using var result = session.Run(
        [
            NamedOnnxValue.CreateFromTensor("input_ids", new DenseTensor<long>(ids, [1, ids.Length])),
            NamedOnnxValue.CreateFromTensor("attention_mask", new DenseTensor<long>(Enumerable.Repeat(1L, ids.Length).ToArray(), [1, ids.Length])),
        ]);

        return [.. result.First(one => one.Name == "sentence_embedding").AsEnumerable<float>()];
    }

    /// <summary>釋放模型：站台關閉時放掉模型</summary>
    public void Dispose() => session.Dispose();
}

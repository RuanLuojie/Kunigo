using System.Text.Json;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.Extensions.Primitives;

namespace Kunigo.Areas.Saas.Core;

/// <summary>JSON 的每一格：畫面用 JSON 送來的內容跟表單一樣，一格一格交給入口的參數</summary>
public sealed class JsonFields : IValueProviderFactory
{
    /// <summary>接上：這一次送來的是 JSON，就把每一格放進入口拿得到的值裡</summary>
    public async Task CreateValueProviderAsync(ValueProviderFactoryContext context)
    {
        var request = context.ActionContext.HttpContext.Request;
        if (!request.HasJsonContentType() || context.ActionContext.ActionDescriptor.Parameters.Any(one => one.BindingInfo?.BindingSource == BindingSource.Body))
        {
            return;
        }

        try
        {
            using var body = await JsonDocument.ParseAsync(request.Body, cancellationToken: context.ActionContext.HttpContext.RequestAborted);
            var fields = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            var lists = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            Spread(body.RootElement, string.Empty, fields, lists);
            context.ValueProviders.Insert(0, new Fields(fields, lists));
        }
        catch (JsonException)
        {
            context.ActionContext.ModelState.AddModelError(string.Empty, "送來的內容讀不出來");
        }
    }

    /// <summary>攤開：一層一層攤成「rows[0].name」這樣的一格；沒有值的不算送來</summary>
    private static void Spread(JsonElement at, string name, Dictionary<string, string> fields, HashSet<string> lists)
    {
        switch (at.ValueKind)
        {
            case JsonValueKind.Object:
                at.EnumerateObject().ToList().ForEach(one => Spread(one.Value, name == string.Empty ? one.Name : $"{name}.{one.Name}", fields, lists));
                break;
            case JsonValueKind.Array:
                lists.Add(name);
                at.EnumerateArray().Select((one, index) => (one, index)).ToList().ForEach(each => Spread(each.one, $"{name}[{each.index}]", fields, lists));
                break;
            case JsonValueKind.Null:
                break;
            default:
                fields[name] = at.ToString();
                break;
        }
    }

    /// <summary>每一格的值：照名稱拿一格；空的清單拿得到，是零筆</summary>
    private sealed class Fields(Dictionary<string, string> fields, HashSet<string> lists) : IEnumerableValueProvider
    {
        /// <summary>開頭：每一格的名稱和它上面每一層的名稱</summary>
        private readonly PrefixContainer names = new([.. fields.Keys, .. lists]);

        /// <summary>有沒有：這個名稱或它底下有沒有送來</summary>
        public bool ContainsPrefix(string prefix) => names.ContainsPrefix(prefix);

        /// <summary>底下有哪幾格：一組「欄名：值」（例：查詢的條件）一格一格收</summary>
        public IDictionary<string, string> GetKeysFromPrefix(string prefix) => names.GetKeysFromPrefix(prefix);

        /// <summary>拿一格：沒送的是沒有</summary>
        public ValueProviderResult GetValue(string key) => fields.TryGetValue(key, out var text) ? new ValueProviderResult(new StringValues(text)) : ValueProviderResult.None;
    }
}

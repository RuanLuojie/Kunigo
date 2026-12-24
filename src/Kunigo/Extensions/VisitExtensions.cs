using System.Net;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization;
using System.Text.Json.Serialization.Metadata;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.WebUtilities;
using Models.Shared;
using Kunigo.Security.Door;

namespace Kunigo.Extensions;

/// <summary>這一次請求送來的每一項：防火牆比對、事件紀錄都拿同一份</summary>
public static class VisitExtensions
{
    /// <summary>JSON 拆開來比的長度：超過的整段當成一格</summary>
    private const int JsonMost = 1_000_000;

    /// <summary>連線設定帶得下的長度：超過的只帶前面一段</summary>
    private const int CarryMost = 60_000;

    /// <summary>一格留的長度：連線設定帶不下時，每一格留前面幾個字</summary>
    private const int ValueMost = 2_000;

    /// <summary>名稱留的長度：JSON 一層一層接起來的名稱留前面幾個字</summary>
    private const int NameMost = 200;

    /// <summary>自己一欄的標頭：標頭的名稱對到事件紀錄的欄；Cloudflare 規則加的標頭用 x-edge- 開頭</summary>
    private static readonly Dictionary<string, Action<event_log, string>> Columns = new()
    {
        ["User-Agent"] = (visit, sent) => visit.user_agent = sent,
        ["Sec-Fetch-Dest"] = (visit, sent) => visit.fetch_dest = sent,
        ["Host"] = (visit, sent) => visit.host = sent,
        ["Sec-Fetch-Mode"] = (visit, sent) => visit.fetch_mode = sent,
        ["Sec-Fetch-Site"] = (visit, sent) => visit.fetch_site = sent,
        ["Sec-Fetch-User"] = (visit, sent) => visit.fetch_user = sent,
        ["Referer"] = (visit, sent) => visit.referer = sent,
        ["Origin"] = (visit, sent) => visit.origin = sent,
        ["Accept"] = (visit, sent) => visit.accept = sent,
        ["Accept-Language"] = (visit, sent) => visit.accept_language = sent,
        ["Accept-Encoding"] = (visit, sent) => visit.accept_encoding = sent,
        ["Content-Type"] = (visit, sent) => visit.request_type = sent,
        ["Cache-Control"] = (visit, sent) => visit.cache_control = sent,
        ["If-None-Match"] = (visit, sent) => visit.if_none_match = sent,
        ["If-Modified-Since"] = (visit, sent) => visit.if_modified_since = sent,
        ["Range"] = (visit, sent) => visit.range = sent,
        ["Sec-Purpose"] = (visit, sent) => visit.sec_purpose = sent,
        ["Priority"] = (visit, sent) => visit.priority = sent,
        ["Sec-GPC"] = (visit, sent) => visit.gpc = sent,
        ["DNT"] = (visit, sent) => visit.dnt = sent,
        ["Sec-CH-UA"] = (visit, sent) => visit.ua_brands = sent,
        ["Sec-CH-UA-Full-Version-List"] = (visit, sent) => visit.ua_full_version = sent,
        ["Sec-CH-UA-Platform"] = (visit, sent) => visit.platform = sent,
        ["Sec-CH-UA-Platform-Version"] = (visit, sent) => visit.platform_version = sent,
        ["Sec-CH-UA-Mobile"] = (visit, sent) => visit.mobile = sent,
        ["Sec-CH-UA-Model"] = (visit, sent) => visit.model = sent,
        ["Sec-CH-UA-Arch"] = (visit, sent) => visit.arch = sent,
        ["Sec-CH-UA-Bitness"] = (visit, sent) => visit.bitness = sent,
        ["Sec-CH-Viewport-Width"] = (visit, sent) => visit.viewport_width = sent,
        ["Sec-CH-DPR"] = (visit, sent) => visit.dpr = sent,
        ["Sec-CH-Device-Memory"] = (visit, sent) => visit.device_memory = sent,
        ["ECT"] = (visit, sent) => visit.ect = sent,
        ["RTT"] = (visit, sent) => visit.rtt = sent,
        ["Downlink"] = (visit, sent) => visit.downlink = sent,
        ["Save-Data"] = (visit, sent) => visit.save_data = sent,
        ["Sec-CH-Prefers-Color-Scheme"] = (visit, sent) => visit.color_scheme = sent,
        ["Sec-CH-Prefers-Reduced-Motion"] = (visit, sent) => visit.reduced_motion = sent,
        ["CF-Ray"] = (visit, sent) => visit.cf_ray = sent,
        ["x-edge-city"] = (visit, sent) => visit.city = sent,
        ["x-edge-region"] = (visit, sent) => visit.region = sent,
        ["x-edge-region-code"] = (visit, sent) => visit.region_code = sent,
        ["x-edge-postal-code"] = (visit, sent) => visit.postal_code = sent,
        ["x-edge-metro-code"] = (visit, sent) => visit.metro_code = sent,
        ["x-edge-continent"] = (visit, sent) => visit.continent = sent,
        ["x-edge-latitude"] = (visit, sent) => visit.latitude = sent,
        ["x-edge-longitude"] = (visit, sent) => visit.longitude = sent,
        ["x-edge-timezone"] = (visit, sent) => visit.timezone = sent,
        ["x-edge-is-eu"] = (visit, sent) => visit.is_eu = sent,
        ["x-edge-tls-version"] = (visit, sent) => visit.tls_version = sent,
        ["x-edge-tls-cipher"] = (visit, sent) => visit.tls_cipher = sent,
        ["x-edge-tls-ciphers-sha1"] = (visit, sent) => visit.tls_ciphers_sha1 = sent,
        ["x-edge-tls-extensions-sha1"] = (visit, sent) => visit.tls_extensions_sha1 = sent,
        ["x-edge-tcp-rtt"] = (visit, sent) => visit.tcp_rtt_ms = sent,
        ["x-edge-quic-rtt"] = (visit, sent) => visit.quic_rtt_ms = sent,
        ["x-edge-http-version"] = (visit, sent) => visit.edge_http_version = sent,
        ["x-edge-time"] = (visit, sent) => visit.edge_time = sent,
        ["x-edge-bot-score"] = (visit, sent) => visit.bot_score = sent,
        ["x-edge-ja3"] = (visit, sent) => visit.ja3 = sent,
        ["x-edge-ja4"] = (visit, sent) => visit.ja4 = sent,
        ["x-edge-verified-bot"] = (visit, sent) => visit.verified_bot = sent,
        ["x-edge-verified-bot-category"] = (visit, sent) => visit.verified_bot_category = sent,
    };

    /// <summary>很多項的欄：存的就是 JSON，交給資料庫時照原樣放進去</summary>
    private static readonly string[] Packed = [nameof(event_log.fields), nameof(event_log.headers), nameof(event_log.files), nameof(event_log.cookie_names)];

    /// <summary>交給資料庫的寫法：欄名對到值，沒有的不寫</summary>
    private static readonly JsonSerializerOptions Facts = new()
    {
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingDefault,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        Converters = { new AddressText(), new PlainText() },
        TypeInfoResolver = new DefaultJsonTypeInfoResolver
        {
            Modifiers = { info => info.Properties.Where(one => Packed.Contains(one.Name)).ToList().ForEach(one => one.CustomConverter = new PackedText()) },
        },
    };

    #region 這一次請求

    /// <summary>這一次請求：讀好的那一份，處理的過程把做成或失敗、為什麼、被哪一條擋寫進去</summary>
    public static event_log Visit(this HttpContext context) =>
        context.Features.Get<event_log>() ?? new event_log();

    /// <summary>讀這一次請求：每一個標頭、表單和 JSON 的每一格、上傳的檔、收到幾個位元組，處理之前就全部讀好</summary>
    public static async Task<event_log> ReadVisitAsync(this HttpContext context)
    {
        if (context.Features.Get<event_log>() is { } held)
        {
            return held;
        }

        var request = context.Request;
        var visit = new event_log
        {
            type = "request",
            path = context.RawPath(),
            query = context.RawQuery(),
            method = request.Method,
            ip_address = context.Connection.RemoteIpAddress,
            country = context.Features.Get<DoorLogic.Visitor>()?.country,
            trace_id = context.TraceIdentifier,
            endpoint = context.GetEndpoint()?.DisplayName,
            http_version = request.Protocol,
            client_port = context.Connection.RemotePort,
            scheme = request.Scheme,
            request_length = request.ContentLength,
            has_cookie = request.Headers.Cookie.Count > 0,
            headers = Pack(request.Headers.Select(one => (one.Key.ToLowerInvariant(), one.Value.Select(sent => sent ?? string.Empty)))),
            cookie_names = JsonSerializer.Serialize(request.Cookies.Keys, Facts),
        };
        Columns.Where(one => request.Headers[one.Key].ToString().Length > 0).ToList().ForEach(one => one.Value(visit, request.Headers[one.Key].ToString()));

        if (context.Features.Get<IHttpRequestBodyDetectionFeature>()?.CanHaveBody == true)
        {
            request.EnableBuffering();

            try
            {
                if (request.HasFormContentType)
                {
                    if (context.GetEndpoint()?.Metadata.GetMetadata<RequestFormLimitsAttribute>() is { } limits)
                    {
                        context.Features.Set<IFormFeature>(new FormFeature(request, new FormOptions
                        {
                            BufferBody = limits.BufferBody,
                            MemoryBufferThreshold = limits.MemoryBufferThreshold,
                            BufferBodyLengthLimit = limits.BufferBodyLengthLimit,
                            ValueCountLimit = limits.ValueCountLimit,
                            KeyLengthLimit = limits.KeyLengthLimit,
                            ValueLengthLimit = limits.ValueLengthLimit,
                            MultipartBoundaryLengthLimit = limits.MultipartBoundaryLengthLimit,
                            MultipartHeadersCountLimit = limits.MultipartHeadersCountLimit,
                            MultipartHeadersLengthLimit = limits.MultipartHeadersLengthLimit,
                            MultipartBodyLengthLimit = limits.MultipartBodyLengthLimit,
                        }));
                    }

                    var form = await request.ReadFormAsync(context.RequestAborted);
                    visit.fields = Pack(form.Select(one => (one.Key, one.Value.Select(sent => sent ?? string.Empty))));
                    visit.files = form.Files.Count == 0 ? null : JsonSerializer.Serialize(form.Files.Select(one => new { name = one.FileName, type = one.ContentType, size = one.Length }), Facts);
                }
                else
                {
                    using var reader = new StreamReader(request.Body, Encoding.UTF8, false, leaveOpen: true);
                    var text = await reader.ReadToEndAsync(context.RequestAborted);
                    var fields = new List<(string, IEnumerable<string>)>();

                    try
                    {
                        if (text.Length is > 0 and <= JsonMost && request.HasJsonContentType())
                        {
                            using var body = JsonDocument.Parse(text);
                            Walk(body.RootElement, string.Empty, fields);
                        }
                    }
                    catch (Exception fault) when (fault is JsonException or InvalidOperationException)
                    {
                        fields.Clear();
                    }

                    visit.fields = text.Length == 0 ? null : Pack(fields.Count == 0 ? [(string.Empty, [text])] : fields);
                }
            }
            catch (InvalidDataException fault)
            {
                visit.reason = fault.Message;

                if (request.ContentType?.StartsWith("application/x-www-form-urlencoded", StringComparison.OrdinalIgnoreCase) == true)
                {
                    request.Body.Position = 0;
                    using var reader = new StreamReader(request.Body, Encoding.UTF8, false, leaveOpen: true);
                    visit.fields = Pack(QueryHelpers.ParseQuery(await reader.ReadToEndAsync(context.RequestAborted)).Select(one => (one.Key, one.Value.Select(sent => sent ?? string.Empty))));
                }
            }
            catch (IOException fault)
            {
                visit.reason = fault.Message;
            }

            visit.body_bytes = request.Body.Length;
            request.Body.Position = 0;
        }

        context.Features.Set(visit);

        return visit;
    }

    /// <summary>交給資料庫的一份：欄名對到值，整份</summary>
    public static string FactsText(this event_log visit) =>
        JsonSerializer.Serialize(visit, Facts);

    /// <summary>每次開連線帶著的一份：同一次請求裡記的每一件事都補得齊，太長的只留前面一段</summary>
    public static string CarriedText(this HttpContext context)
    {
        if (context.Features.Get<Carried>() is null && context.Features.Get<event_log>() is { } visit)
        {
            var text = visit.FactsText();

            if (text.Length > CarryMost)
            {
                var node = JsonNode.Parse(text)!.AsObject();
                node[nameof(event_log.fields)] = Short(node[nameof(event_log.fields)]);
                node[nameof(event_log.files)] = Short(node[nameof(event_log.files)]);
                text = node.ToJsonString(Facts);
            }

            context.Features.Set(new Carried(text));
        }

        return string.Concat(context.Features.Get<Carried>()?.text);
    }

    #endregion

    #region 寫成 JSON

    /// <summary>名稱對到值：同一個名稱送好幾個的是一串</summary>
    private static string Pack(IEnumerable<(string name, IEnumerable<string> sent)> each) =>
        JsonSerializer.Serialize(each.GroupBy(one => Plain(one.name)).ToDictionary(one => one.Key, one => one.SelectMany(part => part.sent).ToList() is { Count: 1 } single ? (object)single[0] : one.SelectMany(part => part.sent).ToList()), Facts);

    /// <summary>往裡面走：一層一層走到每一格的值，沒有值的也記名稱</summary>
    private static void Walk(JsonElement at, string name, List<(string, IEnumerable<string>)> fields)
    {
        switch (at.ValueKind)
        {
            case JsonValueKind.Object when at.EnumerateObject().Any():
                foreach (var one in at.EnumerateObject())
                {
                    var inner = name.Length == 0 ? one.Name : name + "." + one.Name;
                    Walk(one.Value, inner[..Math.Min(inner.Length, NameMost)], fields);
                }

                break;
            case JsonValueKind.Array when at.GetArrayLength() > 0:
                foreach (var one in at.EnumerateArray())
                {
                    Walk(one, name, fields);
                }

                break;
            case JsonValueKind.String:
                fields.Add((name, [at.GetString()!]));
                break;
            default:
                fields.Add((name, [at.GetRawText()]));
                break;
        }
    }

    /// <summary>留前面一段：一格一格放，放到滿為止</summary>
    private static JsonNode? Short(JsonNode? node)
    {
        var room = CarryMost / 2;

        JsonNode? Cut(JsonNode? at)
        {
            if (at is JsonValue value && value.TryGetValue<string>(out var text))
            {
                text = text[..Math.Min(text.Length, ValueMost)];
                room -= text.Length;

                return text;
            }

            return at?.DeepClone();
        }

        JsonArray Some(JsonArray list) =>
            new([.. list.TakeWhile(_ => room > 0).Select(one => one is JsonObject inner ? Each(inner) : Cut(one))]);

        JsonObject Each(JsonObject list) =>
            new(list.TakeWhile(_ => room > 0).Select(one =>
            {
                room -= one.Key.Length;

                return KeyValuePair.Create(one.Key, one.Value is JsonArray inner ? Some(inner) : Cut(one.Value));
            }).ToList());

        return node switch { JsonObject list => Each(list), JsonArray list => Some(list), _ => node };
    }

    /// <summary>資料庫存不下的字：空字元寫成網址編碼的樣子</summary>
    private static string Plain(string text) =>
        text.Replace("\0", "%00");

    /// <summary>開連線帶著的那一份：一次請求只寫一次</summary>
    private sealed record Carried(string text);

    /// <summary>位址寫成字</summary>
    private sealed class AddressText : JsonConverter<IPAddress>
    {
        /// <summary>讀：只用來寫</summary>
        public override IPAddress Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) => throw new NotSupportedException();

        /// <summary>寫：位址本身</summary>
        public override void Write(Utf8JsonWriter writer, IPAddress value, JsonSerializerOptions options) => writer.WriteStringValue(value.ToString());
    }

    /// <summary>字寫成資料庫存得下的樣子</summary>
    private sealed class PlainText : JsonConverter<string>
    {
        /// <summary>讀：只用來寫</summary>
        public override string Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) => throw new NotSupportedException();

        /// <summary>寫：空字元換掉</summary>
        public override void Write(Utf8JsonWriter writer, string value, JsonSerializerOptions options) => writer.WriteStringValue(Plain(value));

        /// <summary>寫名稱：照原樣</summary>
        public override void WriteAsPropertyName(Utf8JsonWriter writer, string value, JsonSerializerOptions options) => writer.WritePropertyName(value);
    }

    /// <summary>已經是 JSON 的照原樣放進去</summary>
    private sealed class PackedText : JsonConverter<string>
    {
        /// <summary>讀：只用來寫</summary>
        public override string Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) => throw new NotSupportedException();

        /// <summary>寫：照原樣</summary>
        public override void Write(Utf8JsonWriter writer, string value, JsonSerializerOptions options) => writer.WriteRawValue(value);
    }

    #endregion
}

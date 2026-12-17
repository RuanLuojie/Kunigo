using System.Net;
using System.Reflection;
using System.Text.Json.Serialization;
using Models.Event;

namespace Kunigo.Security.Audit;

/// <summary>事件紀錄：一次請求、一次例外各組成 event_log 的一列</summary>
/// <remarks>site 由資料庫依連線的 Application Name 填；登入事件由資料庫在寫進登入那一刻自己記；封鎖判定、安全信由資料庫依 detection_rule 執行。</remarks>
public static class AuditLogic
{
    /// <summary>一次請求；照實記下事實，是哪一種請求由資料庫（event_log.request_kind）算</summary>
    /// <param name="visit">這次請求送來的每一項（處理之前就知道的）</param>
    /// <param name="statusCode">狀態碼</param>
    /// <param name="responseType">站台回的 Content-Type；沒有內容為空</param>
    /// <param name="responseLength">站台回了幾個位元組</param>
    /// <param name="endpoint">對到的功能（路由的名稱）；沒對到為空</param>
    /// <param name="blockedBy">被哪幾條擋；沒被擋為空</param>
    /// <param name="redirectTo">轉址轉到哪裡；沒轉為空</param>
    /// <param name="traceId">請求識別碼</param>
    /// <param name="elapsed">耗時</param>
    /// <param name="employeeNo">登入者 AD；未登入為空</param>
    public static List<event_log> Access(Visit visit, int statusCode, string? responseType, long responseLength, string? endpoint, string? blockedBy, string? redirectTo, string traceId, TimeSpan elapsed, string? employeeNo) =>
        [new event_log
        {
            type = "request",
            employee_no = employeeNo,
            path = visit.path,
            query = visit.query,
            method = visit.method,
            status_code = statusCode,
            ip_address = visit.ip_address,
            country = visit.country,
            user_agent = visit.user_agent,
            trace_id = traceId,
            duration_ms = Math.Round((decimal)elapsed.TotalMilliseconds, 2),
            fetch_dest = visit.fetch_dest,
            host = visit.host,
            http_version = visit.http_version,
            client_port = visit.client_port,
            scheme = visit.scheme,
            fetch_mode = visit.fetch_mode,
            fetch_site = visit.fetch_site,
            fetch_user = visit.fetch_user,
            referer = visit.referer,
            origin = visit.origin,
            accept = visit.accept,
            accept_language = visit.accept_language,
            accept_encoding = visit.accept_encoding,
            request_type = visit.request_type,
            request_length = visit.request_length,
            cache_control = visit.cache_control,
            if_none_match = visit.if_none_match,
            if_modified_since = visit.if_modified_since,
            range = visit.range,
            sec_purpose = visit.sec_purpose,
            priority = visit.priority,
            gpc = visit.gpc,
            dnt = visit.dnt,
            has_cookie = visit.has_cookie,
            ua_brands = visit.ua_brands,
            ua_full_version = visit.ua_full_version,
            platform = visit.platform,
            platform_version = visit.platform_version,
            mobile = visit.mobile,
            model = visit.model,
            arch = visit.arch,
            bitness = visit.bitness,
            viewport_width = visit.viewport_width,
            dpr = visit.dpr,
            device_memory = visit.device_memory,
            ect = visit.ect,
            rtt = visit.rtt,
            downlink = visit.downlink,
            save_data = visit.save_data,
            color_scheme = visit.color_scheme,
            reduced_motion = visit.reduced_motion,
            cf_ray = visit.cf_ray,
            city = visit.city,
            region = visit.region,
            region_code = visit.region_code,
            postal_code = visit.postal_code,
            metro_code = visit.metro_code,
            continent = visit.continent,
            latitude = visit.latitude,
            longitude = visit.longitude,
            timezone = visit.timezone,
            is_eu = visit.is_eu,
            asn = visit.asn,
            tls_version = visit.tls_version,
            tls_cipher = visit.tls_cipher,
            tls_ciphers_sha1 = visit.tls_ciphers_sha1,
            tls_extensions_sha1 = visit.tls_extensions_sha1,
            tcp_rtt_ms = visit.tcp_rtt_ms,
            quic_rtt_ms = visit.quic_rtt_ms,
            edge_http_version = visit.edge_http_version,
            edge_time = visit.edge_time,
            bot_score = visit.bot_score,
            ja3 = visit.ja3,
            ja4 = visit.ja4,
            verified_bot = visit.verified_bot,
            verified_bot_category = visit.verified_bot_category,
            response_type = new[] { responseType }.Where(one => !string.IsNullOrEmpty(one)).FirstOrDefault(),
            response_length = responseLength,
            endpoint = endpoint,
            blocked_by = blockedBy,
            redirect_to = new[] { redirectTo }.Where(one => !string.IsNullOrEmpty(one)).FirstOrDefault(),
        }];

    /// <summary>一次未處理的例外</summary>
    /// <param name="path">路徑與查詢字串</param>
    /// <param name="traceId">請求識別碼</param>
    /// <param name="method">方法</param>
    /// <param name="statusCode">狀態碼</param>
    /// <param name="ipAddress">來源位址</param>
    /// <param name="error">例外</param>
    /// <param name="employeeNo">登入者 AD；未登入為空</param>
    public static List<event_log> Error(string path, string traceId, string method, int statusCode, IPAddress? ipAddress, Exception error, string? employeeNo) =>
        [new event_log
        {
            type = "error",
            employee_no = employeeNo,
            path = path,
            trace_id = traceId,
            method = method,
            status_code = statusCode,
            ip_address = ipAddress,
            function_name = new[] { error.TargetSite }.OfType<MethodBase>().Select(site => site.DeclaringType + "." + site.Name).FirstOrDefault(),
            message = error.Message,
            stack_trace = error.StackTrace,
        }];

    #region 模型

    /// <summary>這次請求送來的每一項：處理之前就知道的事實，屬性名同 event_log 的欄；沒送來是空的</summary>
    /// <remarks>擋人（偵測規則看哪一欄、黑名單比哪一欄）、記請求、登入時寫進那一筆登入都用這一份。</remarks>
    public class Visit
    {
        /// <summary>路徑（原樣，沒解開編碼）</summary>
        public string? path { get; set; }

        /// <summary>「?」後面那段（原樣）；沒有是空的</summary>
        public string? query { get; set; }

        /// <summary>方法</summary>
        public string method { get; set; } = string.Empty;

        /// <summary>來源位址；黑名單的 ip、network 另外比</summary>
        [JsonIgnore]
        public IPAddress? ip_address { get; set; }

        /// <summary>來源國家（CF-IPCountry）；未經 Cloudflare 是空的</summary>
        public string? country { get; set; }

        /// <summary>瀏覽器識別字（User-Agent）</summary>
        public string? user_agent { get; set; }

        /// <summary>瀏覽器送來的 Sec-Fetch-Dest，原樣存</summary>
        public string? fetch_dest { get; set; }

        /// <summary>打的網域（Host），原樣存。</summary>
        public string? host { get; set; }

        /// <summary>送到站台的 HTTP 版本（例 HTTP/1.1、HTTP/2）。</summary>
        public string? http_version { get; set; }

        /// <summary>連到站台的那一端的 port；經通道時是通道的 port。</summary>
        public int? client_port { get; set; }

        /// <summary>訪客連進來用 http 還是 https（經 Cloudflare 時照它送的 X-Forwarded-Proto）。</summary>
        public string? scheme { get; set; }

        /// <summary>瀏覽器送來的 Sec-Fetch-Mode，原樣存（navigate＝換頁、no-cors＝頁面帶的檔、cors＝頁面上的程式抓的）。</summary>
        public string? fetch_mode { get; set; }

        /// <summary>瀏覽器送來的 Sec-Fetch-Site，原樣存（none＝自己打網址、same-origin＝站內、same-site、cross-site＝別的網站）。</summary>
        public string? fetch_site { get; set; }

        /// <summary>瀏覽器送來的 Sec-Fetch-User，原樣存（?1＝使用者點了才發生）。</summary>
        public string? fetch_user { get; set; }

        /// <summary>從哪一頁來（Referer），原樣存。</summary>
        public string? referer { get; set; }

        /// <summary>表單、程式從哪個網站送來（Origin），原樣存。</summary>
        public string? origin { get; set; }

        /// <summary>要的格式（Accept），原樣存。</summary>
        public string? accept { get; set; }

        /// <summary>語言（Accept-Language），原樣存。</summary>
        public string? accept_language { get; set; }

        /// <summary>接受的壓縮（Accept-Encoding），原樣存。</summary>
        public string? accept_encoding { get; set; }

        /// <summary>送來的內容種類（請求的 Content-Type），原樣存；內容本身不記。</summary>
        public string? request_type { get; set; }

        /// <summary>送來的內容有幾個位元組（Content-Length）。</summary>
        public long? request_length { get; set; }

        /// <summary>Cache-Control，原樣存（例 max-age=0＝按了重新整理）。</summary>
        public string? cache_control { get; set; }

        /// <summary>If-None-Match（快取比對），原樣存。</summary>
        public string? if_none_match { get; set; }

        /// <summary>If-Modified-Since（快取比對），原樣存。</summary>
        public string? if_modified_since { get; set; }

        /// <summary>Range（只要檔案的一段），原樣存。</summary>
        public string? range { get; set; }

        /// <summary>Sec-Purpose（例 prefetch＝預先載入），原樣存。</summary>
        public string? sec_purpose { get; set; }

        /// <summary>Priority（優先順序），原樣存。</summary>
        public string? priority { get; set; }

        /// <summary>Sec-GPC（請不要賣或分享我的資料），原樣存。</summary>
        public string? gpc { get; set; }

        /// <summary>DNT（請不要追蹤我），原樣存。</summary>
        public string? dnt { get; set; }

        /// <summary>有沒有帶 cookie；cookie 是登入的票，內容不記。</summary>
        public bool has_cookie { get; set; }

        /// <summary>瀏覽器（Sec-CH-UA），原樣存。</summary>
        public string? ua_brands { get; set; }

        /// <summary>瀏覽器完整版本（Sec-CH-UA-Full-Version-List），原樣存。</summary>
        public string? ua_full_version { get; set; }

        /// <summary>作業系統（Sec-CH-UA-Platform），原樣存。</summary>
        public string? platform { get; set; }

        /// <summary>作業系統版本（Sec-CH-UA-Platform-Version），原樣存。</summary>
        public string? platform_version { get; set; }

        /// <summary>是不是手機（Sec-CH-UA-Mobile，?1＝是），原樣存。</summary>
        public string? mobile { get; set; }

        /// <summary>手機型號（Sec-CH-UA-Model），原樣存。</summary>
        public string? model { get; set; }

        /// <summary>CPU 架構（Sec-CH-UA-Arch），原樣存。</summary>
        public string? arch { get; set; }

        /// <summary>32 或 64 位元（Sec-CH-UA-Bitness），原樣存。</summary>
        public string? bitness { get; set; }

        /// <summary>視窗寬度（Sec-CH-Viewport-Width），原樣存。</summary>
        public string? viewport_width { get; set; }

        /// <summary>像素比（Sec-CH-DPR），原樣存。</summary>
        public string? dpr { get; set; }

        /// <summary>裝置記憶體 GB（Sec-CH-Device-Memory），原樣存。</summary>
        public string? device_memory { get; set; }

        /// <summary>網路速度等級（ECT，例 4g），原樣存。</summary>
        public string? ect { get; set; }

        /// <summary>瀏覽器估的網路來回毫秒（RTT），原樣存。</summary>
        public string? rtt { get; set; }

        /// <summary>瀏覽器估的下載 Mbps（Downlink），原樣存。</summary>
        public string? downlink { get; set; }

        /// <summary>省流量模式（Save-Data），原樣存。</summary>
        public string? save_data { get; set; }

        /// <summary>深色或淺色（Sec-CH-Prefers-Color-Scheme），原樣存。</summary>
        public string? color_scheme { get; set; }

        /// <summary>減少動畫（Sec-CH-Prefers-Reduced-Motion），原樣存。</summary>
        public string? reduced_motion { get; set; }

        /// <summary>Cloudflare 的 Ray 編號，結尾三碼是機房；未經 Cloudflare 是空的。</summary>
        public string? cf_ray { get; set; }

        /// <summary>城市（Cloudflare 的 cf-ipcity）。</summary>
        public string? city { get; set; }

        /// <summary>地區（cf-region）。</summary>
        public string? region { get; set; }

        /// <summary>地區代碼（cf-region-code）。</summary>
        public string? region_code { get; set; }

        /// <summary>郵遞區號（cf-postal-code）。</summary>
        public string? postal_code { get; set; }

        /// <summary>都會區代碼（cf-metro-code）。</summary>
        public string? metro_code { get; set; }

        /// <summary>洲（cf-ipcontinent）。</summary>
        public string? continent { get; set; }

        /// <summary>緯度（cf-iplatitude）。</summary>
        public string? latitude { get; set; }

        /// <summary>經度（cf-iplongitude）。</summary>
        public string? longitude { get; set; }

        /// <summary>時區（cf-timezone）。</summary>
        public string? timezone { get; set; }

        /// <summary>是不是在歐盟（Cloudflare 規則送的 x-edge-is-eu，ip.src.is_in_european_union）。</summary>
        public string? is_eu { get; set; }

        /// <summary>哪一家電信、機房的網路編號（x-edge-asn，ip.src.asnum）。</summary>
        public string? asn { get; set; }

        /// <summary>訪客到 Cloudflare 的 TLS 版本（x-edge-tls-version，cf.tls_version）。</summary>
        public string? tls_version { get; set; }

        /// <summary>TLS 加密方式（x-edge-tls-cipher，cf.tls_cipher）。</summary>
        public string? tls_cipher { get; set; }

        /// <summary>TLS 握手列的加密方式指紋（x-edge-tls-ciphers-sha1，cf.tls_client_ciphers_sha1）；同一支程式每次一樣。</summary>
        public string? tls_ciphers_sha1 { get; set; }

        /// <summary>TLS 握手的擴充指紋（x-edge-tls-extensions-sha1，cf.tls_client_extensions_sha1）。</summary>
        public string? tls_extensions_sha1 { get; set; }

        /// <summary>訪客到 Cloudflare 的 TCP 來回毫秒（x-edge-tcp-rtt，cf.timings.client_tcp_rtt_msec）。</summary>
        public string? tcp_rtt_ms { get; set; }

        /// <summary>訪客到 Cloudflare 的 QUIC 來回毫秒（x-edge-quic-rtt，cf.timings.client_quic_rtt_msec）。</summary>
        public string? quic_rtt_ms { get; set; }

        /// <summary>訪客到 Cloudflare 的 HTTP 版本（x-edge-http-version，http.request.version）。</summary>
        public string? edge_http_version { get; set; }

        /// <summary>Cloudflare 收到的時間，毫秒（x-edge-time，http.request.timestamp.msec）。</summary>
        public string? edge_time { get; set; }

        /// <summary>機器人分數 1–99（x-edge-bot-score，cf.bot_management.score，企業方案）。</summary>
        public string? bot_score { get; set; }

        /// <summary>JA3 指紋（x-edge-ja3，企業方案）。</summary>
        public string? ja3 { get; set; }

        /// <summary>JA4 指紋（x-edge-ja4，企業方案）。</summary>
        public string? ja4 { get; set; }

        /// <summary>是不是已驗證的爬蟲（x-edge-verified-bot，企業方案）。</summary>
        public string? verified_bot { get; set; }

        /// <summary>已驗證爬蟲的種類（x-edge-verified-bot-category，企業方案）。</summary>
        public string? verified_bot_category { get; set; }
    }

    #endregion
}

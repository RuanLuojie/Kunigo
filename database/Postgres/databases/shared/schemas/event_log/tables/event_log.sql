-- 事件紀錄：每個站台發生過的事，一件一列，讓偵測規則判定、監控台顯示
CREATE TABLE event_log.event_log (
    id bigint NOT NULL,
    type character varying(20) NOT NULL,
    site character varying(20) DEFAULT NULLIF(current_setting('application_name'::text), ''::text) NOT NULL,
    employee_no character varying(40),
    target character varying(255),
    ip_address inet,
    country character(2),
    user_agent text,
    method text,
    path text,
    query text,
    status_code integer,
    duration_ms numeric(10,2),
    trace_id character varying(64),
    function_name text,
    message text,
    stack_trace text,
    device character varying(64),
    device_name text,
    notice_token character varying(64),
    fetch_dest text,
    host text,
    http_version text,
    client_port integer,
    scheme text,
    fetch_mode text,
    fetch_site text,
    fetch_user text,
    referer text,
    origin text,
    accept text,
    accept_language text,
    accept_encoding text,
    request_type text,
    request_length bigint,
    cache_control text,
    if_none_match text,
    if_modified_since text,
    range text,
    sec_purpose text,
    priority text,
    gpc text,
    dnt text,
    has_cookie boolean,
    ua_brands text,
    ua_full_version text,
    platform text,
    platform_version text,
    mobile text,
    model text,
    arch text,
    bitness text,
    viewport_width text,
    dpr text,
    device_memory text,
    ect text,
    rtt text,
    downlink text,
    save_data text,
    color_scheme text,
    reduced_motion text,
    cf_ray text,
    city text,
    region text,
    region_code text,
    postal_code text,
    metro_code text,
    continent text,
    latitude text,
    longitude text,
    timezone text,
    is_eu text,
    asn text,
    tls_version text,
    tls_cipher text,
    tls_ciphers_sha1 text,
    tls_extensions_sha1 text,
    tcp_rtt_ms text,
    quic_rtt_ms text,
    edge_http_version text,
    edge_time text,
    bot_score text,
    ja3 text,
    ja4 text,
    verified_bot text,
    verified_bot_category text,
    response_type text,
    response_length bigint,
    endpoint text,
    blocked_by text,
    redirect_to text,
    kind character varying(20),
    new_device boolean,
    new_country boolean,
    from_cloud boolean,
    role text,
    result character varying(10),
    reason text,
    fields jsonb,
    headers jsonb,
    files jsonb,
    body_bytes bigint,
    cookie_names jsonb,
    sender text,
    reply_to text,
    subject text,
    links jsonb,
    attachments jsonb,
    sender_check text,
    sender_host text,
    recipient_count integer,
    matched integer[],
    block_id integer,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE event_log.event_log IS '發生過的事：一件一列，只新增不改寫，全部留著。信任度（是不是新裝置、新網段、新國家、登入多久、最近改過什麼）與最後登入都由 view 從這裡算。';

COMMENT ON COLUMN event_log.event_log.id IS '[每一種] 編號。';

COMMENT ON COLUMN event_log.event_log.type IS '[每一種] 事件種類：哪一種事；request＝一次請求（細分成哪一種看 kind）；login＝登入成功；login_failed＝登入失敗；login_blocked＝帳號、信箱或信箱的網域在黑名單上而不放行（不算登入失敗）；device_request＝新裝置密碼通過、等已登入的裝置核准；join_request＝新裝置密碼通過、還沒有任何一台登入著的裝置，等設定連結；device_add＝已登入的裝置核准一台新裝置；device_join＝用設定連結或加入碼加入一台裝置；device_refused＝本人拒絕一台等核准的新裝置（跟本人登入著的裝置不同網段）；logout_all＝登出所有裝置；vault_new＝建立保險箱；vault_open＝打開保險箱；mail_in＝人員的公司信箱收到一封信，寄件人在黑名單上而沒收下的也算；mail_out＝寄出一封信；error＝沒被接住的錯誤；address_ask＝開始檢查站台網址有沒有接到這個站台；address＝那一次檢查走到站台了；change＝在站台的畫面上做了一次新增、修改、刪除、復原（畫面上的紀錄，由 vw_event_log 攤開）。';

COMMENT ON COLUMN event_log.event_log.site IS '[每一種] 站台：發生在哪個站台；web、line、landing、mail。由資料庫從連線的 Application Name 填，站台不送。';

COMMENT ON COLUMN event_log.event_log.employee_no IS '[每一種] 人員帳號：當時是誰，存人員的 AD；沒登入是空的。[login_failed] 被嘗試的信箱是現有帳號時，記那個帳號。';

COMMENT ON COLUMN event_log.event_log.target IS '[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused][change][address_ask][address] 事件對象：這件事動到的對象；[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 登入的信箱；[change] 改的那一筆當時的名稱；[address_ask][address] 檢查的網址。';

COMMENT ON COLUMN event_log.event_log.ip_address IS '[request][error][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused][address] IP 位址：訪客的 IP（ip_range.visitor 認出來的）。';

COMMENT ON COLUMN event_log.event_log.country IS '[request][error][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 國家：訪客的國家（ISO 兩碼），寫進來時照 IP 查；查不到是空的。';

COMMENT ON COLUMN event_log.event_log.user_agent IS '[request][error][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 瀏覽器識別字：用戶端送來的裝置字串，原樣存。';

COMMENT ON COLUMN event_log.event_log.method IS '[request][error] 請求方法：請求的方法。';

COMMENT ON COLUMN event_log.event_log.path IS '[request][error] 請求路徑：請求的路徑；常駐服務的錯誤是哪一輪工作。';

COMMENT ON COLUMN event_log.event_log.query IS '[request][error] 網址參數：網址「?」後面那段（不含「?」），照送來的原樣；沒有是空的。偵測規則看請求內容時用。';

COMMENT ON COLUMN event_log.event_log.status_code IS '[request][error] 狀態碼：回給用戶端的狀態碼。';

COMMENT ON COLUMN event_log.event_log.duration_ms IS '[request] 處理時間：從收到到回完花了幾毫秒。';

COMMENT ON COLUMN event_log.event_log.trace_id IS '[request][error][change] 請求識別碼：同一次請求的識別碼；請求與它引起的錯誤、敏感動作用它串起來。';

COMMENT ON COLUMN event_log.event_log.function_name IS '[error] 錯誤函式：出錯的函式，完整簽章。';

COMMENT ON COLUMN event_log.event_log.message IS '[error] 錯誤訊息；[change] JSON：page 是哪一頁、no 是那一筆的編號、action 是 create、update、delete、restore、changes 是改了的每一個欄位（name、from、to）。';

COMMENT ON COLUMN event_log.event_log.stack_trace IS '[error] 呼叫堆疊。';

COMMENT ON COLUMN event_log.event_log.device IS '[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused][change][address_ask][address] 登入編號：那一次登入（票）的編號；[logout_all] 那一筆登出所有裝置的編號。';

COMMENT ON COLUMN event_log.event_log.device_name IS '[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused][vault_open] 裝置名稱：那一次登入的裝置名稱（我的裝置列表上的名稱），安全信的「裝置」照它寫；[change] 做這件事的裝置名稱。';

COMMENT ON COLUMN event_log.event_log.notice_token IS '[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 安全信「不是我」連結的權杖（那一次登入的登出所有裝置權杖）；[address_ask][address] 那一次檢查的代碼。';

COMMENT ON COLUMN event_log.event_log.created_at IS '[每一種] 發生的時刻。';

COMMENT ON COLUMN event_log.event_log.updated_at IS '[每一種] 最後一次改動的時刻；紀錄不改寫，與發生的時刻相同。';

ALTER TABLE event_log.event_log ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME event_log.event_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY event_log.event_log
    ADD CONSTRAINT event_log_pkey PRIMARY KEY (id);

CREATE INDEX event_log_change ON event_log.event_log USING btree (((((CASE WHEN ((type)::text = 'change'::text) THEN (message)::jsonb END) ->> 'page'))::character varying(40)), ((((CASE WHEN ((type)::text = 'change'::text) THEN (message)::jsonb END) ->> 'no'))::character varying(64)), id) WHERE ((type)::text = 'change'::text);

CREATE INDEX event_log_employee_country ON event_log.event_log USING btree (employee_no, country, created_at);

CREATE INDEX event_log_employee_created ON event_log.event_log USING btree (employee_no, created_at DESC);

CREATE INDEX event_log_employee_device ON event_log.event_log USING btree (employee_no, user_agent, created_at);

CREATE INDEX event_log_employee_type_device ON event_log.event_log USING btree (employee_no, type, device);

CREATE INDEX event_log_ip ON event_log.event_log USING btree (ip_address);

CREATE INDEX event_log_ip_used ON event_log.event_log USING btree (ip_address, created_at) WHERE ((type)::text = 'request'::text AND employee_no IS NOT NULL);

CREATE INDEX event_log_target_created ON event_log.event_log USING btree (target, created_at DESC);

CREATE INDEX event_log_trace ON event_log.event_log USING btree (trace_id);

CREATE INDEX event_log_type_created ON event_log.event_log USING btree (type, created_at DESC);

CREATE INDEX event_log_failed_device ON event_log.event_log USING btree (device) WHERE ((type)::text = 'login_failed'::text);

CREATE TRIGGER event_log_merge_change BEFORE INSERT ON event_log.event_log FOR EACH ROW WHEN (((new.type)::text = 'change'::text)) EXECUTE FUNCTION event_log.merge_change();

CREATE TRIGGER event_log_take BEFORE INSERT ON event_log.event_log FOR EACH ROW EXECUTE FUNCTION event_log.take_event();

CREATE TRIGGER event_log_keep_created_at BEFORE UPDATE ON event_log.event_log FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER event_log_moddatetime BEFORE UPDATE ON event_log.event_log FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

CREATE TRIGGER event_log_judge AFTER INSERT ON event_log.event_log FOR EACH ROW EXECUTE FUNCTION event_log.judge_event();

COMMENT ON COLUMN event_log.event_log.fetch_dest IS '[request] 請求用途：瀏覽器送來的 Sec-Fetch-Dest，原樣存（例 document＝直接打開的頁、empty＝頁面上的程式抓的、style、script、image）；沒送是空的。';

COMMENT ON COLUMN event_log.event_log.host IS '[request][address] 連線網域：打的網域（Host），原樣存。';

COMMENT ON COLUMN event_log.event_log.http_version IS '[request] HTTP 版本：接網域的程式、這台電腦的瀏覽器連到 Kunigo 用的 HTTP 版本（例 HTTP/1.1、HTTP/2）。';

COMMENT ON COLUMN event_log.event_log.client_port IS '[request] 連線埠：對外的那一層連到站台的那一端的 port。';

COMMENT ON COLUMN event_log.event_log.scheme IS '[request] 連線協定：訪客用 http 還是 https，照站台網址；在這台電腦上直接開的是 http。';

COMMENT ON COLUMN event_log.event_log.fetch_mode IS '[request] 請求模式：瀏覽器送來的 Sec-Fetch-Mode，原樣存（navigate＝換頁、no-cors＝頁面帶的檔、cors＝頁面上的程式抓的）。';

COMMENT ON COLUMN event_log.event_log.fetch_site IS '[request] 請求來源關係：瀏覽器送來的 Sec-Fetch-Site，原樣存（none＝自己打網址、same-origin＝站內、same-site、cross-site＝別的網站）。';

COMMENT ON COLUMN event_log.event_log.fetch_user IS '[request] 使用者觸發：瀏覽器送來的 Sec-Fetch-User，原樣存（?1＝使用者點了才發生）。';

COMMENT ON COLUMN event_log.event_log.referer IS '[request] 來源頁面：從哪一頁來（Referer），原樣存。';

COMMENT ON COLUMN event_log.event_log.origin IS '[request] 來源網站：表單、程式從哪個網站送來（Origin），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept IS '[request] 接受格式：要的格式（Accept），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept_language IS '[request] 接受語言：語言（Accept-Language），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept_encoding IS '[request] 接受壓縮格式：接受的壓縮（Accept-Encoding），原樣存。';

COMMENT ON COLUMN event_log.event_log.request_type IS '[request] 請求內容種類：送來的內容種類（請求的 Content-Type），原樣存；內容在 fields、files。';

COMMENT ON COLUMN event_log.event_log.request_length IS '[request] 請求內容長度：送來的內容有幾個位元組（Content-Length）。';

COMMENT ON COLUMN event_log.event_log.cache_control IS '[request] 快取控制：Cache-Control，原樣存（例 max-age=0＝按了重新整理）。';

COMMENT ON COLUMN event_log.event_log.if_none_match IS '[request] 快取標記比對：If-None-Match（快取比對），原樣存。';

COMMENT ON COLUMN event_log.event_log.if_modified_since IS '[request] 快取時間比對：If-Modified-Since（快取比對），原樣存。';

COMMENT ON COLUMN event_log.event_log.range IS '[request] 下載範圍：Range（只要檔案的一段），原樣存。';

COMMENT ON COLUMN event_log.event_log.sec_purpose IS '[request] 預先載入標示：Sec-Purpose（例 prefetch＝預先載入），原樣存。';

COMMENT ON COLUMN event_log.event_log.priority IS '[request] 請求優先順序：Priority（優先順序），原樣存。';

COMMENT ON COLUMN event_log.event_log.gpc IS '[request] 隱私權控制訊號：Sec-GPC（請不要賣或分享我的資料），原樣存。';

COMMENT ON COLUMN event_log.event_log.dnt IS '[request] 拒絕追蹤訊號：DNT（請不要追蹤我），原樣存。';

COMMENT ON COLUMN event_log.event_log.has_cookie IS '[request] Cookie 有無：有沒有帶 cookie；cookie 是登入的票，只在 cookie_names 記名稱。';

COMMENT ON COLUMN event_log.event_log.ua_brands IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 瀏覽器名稱：瀏覽器（Sec-CH-UA），原樣存。';

COMMENT ON COLUMN event_log.event_log.ua_full_version IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 瀏覽器完整版本（Sec-CH-UA-Full-Version-List），原樣存。';

COMMENT ON COLUMN event_log.event_log.platform IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 作業系統（Sec-CH-UA-Platform），原樣存。';

COMMENT ON COLUMN event_log.event_log.platform_version IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 作業系統版本（Sec-CH-UA-Platform-Version），原樣存。';

COMMENT ON COLUMN event_log.event_log.mobile IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 手機裝置：是不是手機（Sec-CH-UA-Mobile，?1＝是），原樣存。';

COMMENT ON COLUMN event_log.event_log.model IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 手機型號（Sec-CH-UA-Model），原樣存。';

COMMENT ON COLUMN event_log.event_log.arch IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] CPU 架構（Sec-CH-UA-Arch），原樣存。';

COMMENT ON COLUMN event_log.event_log.bitness IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 系統位元數：32 或 64 位元（Sec-CH-UA-Bitness），原樣存。';

COMMENT ON COLUMN event_log.event_log.viewport_width IS '[request] 視窗寬度（Sec-CH-Viewport-Width），原樣存。';

COMMENT ON COLUMN event_log.event_log.dpr IS '[request] 螢幕像素比：像素比（Sec-CH-DPR），原樣存。';

COMMENT ON COLUMN event_log.event_log.device_memory IS '[request] 裝置記憶體：裝置記憶體 GB（Sec-CH-Device-Memory），原樣存。';

COMMENT ON COLUMN event_log.event_log.ect IS '[request] 網路速度等級（ECT，例 4g），原樣存。';

COMMENT ON COLUMN event_log.event_log.rtt IS '[request] 網路來回時間：瀏覽器估的網路來回毫秒（RTT），原樣存。';

COMMENT ON COLUMN event_log.event_log.downlink IS '[request] 下載速度：瀏覽器估的下載 Mbps（Downlink），原樣存。';

COMMENT ON COLUMN event_log.event_log.save_data IS '[request] 省流量模式（Save-Data），原樣存。';

COMMENT ON COLUMN event_log.event_log.color_scheme IS '[request] 深淺色模式：深色或淺色（Sec-CH-Prefers-Color-Scheme），原樣存。';

COMMENT ON COLUMN event_log.event_log.reduced_motion IS '[request] 減少動畫設定：減少動畫（Sec-CH-Prefers-Reduced-Motion），原樣存。';

COMMENT ON COLUMN event_log.event_log.cf_ray IS '[request] Cloudflare Ray 編號：Cloudflare 的 Ray 編號，結尾三碼是機房；未經 Cloudflare 是空的；Cloudflare 帶來的每一欄都要帶著 Kunigo 放在那裡的那一組字才記。';

COMMENT ON COLUMN event_log.event_log.city IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 城市（Cloudflare 規則送的 x-edge-city，ip.src.city）。';

COMMENT ON COLUMN event_log.event_log.region IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 地區（x-edge-region）。';

COMMENT ON COLUMN event_log.event_log.region_code IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 地區代碼（x-edge-region-code）。';

COMMENT ON COLUMN event_log.event_log.postal_code IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 郵遞區號（x-edge-postal-code）。';

COMMENT ON COLUMN event_log.event_log.metro_code IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 都會區代碼（x-edge-metro-code）。';

COMMENT ON COLUMN event_log.event_log.continent IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 洲別：洲（x-edge-continent）。';

COMMENT ON COLUMN event_log.event_log.latitude IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 緯度（x-edge-latitude）。';

COMMENT ON COLUMN event_log.event_log.longitude IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 經度（x-edge-longitude）。';

COMMENT ON COLUMN event_log.event_log.timezone IS '[request][login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused] 時區（x-edge-timezone）。';

COMMENT ON COLUMN event_log.event_log.is_eu IS '[request] 歐盟地區：是不是在歐盟（Cloudflare 規則送的 x-edge-is-eu，ip.src.is_in_european_union）。';

COMMENT ON COLUMN event_log.event_log.asn IS '[有 ip_address 的每一種] 網路編號：哪一家電信、機房的網路編號（AS 編號），寫進來時照 IP 查；查不到（例：內網）是空的。';

COMMENT ON COLUMN event_log.event_log.tls_version IS '[request] TLS 版本：訪客到 Cloudflare 的 TLS 版本（x-edge-tls-version，cf.tls_version）。';

COMMENT ON COLUMN event_log.event_log.tls_cipher IS '[request] TLS 加密方式（x-edge-tls-cipher，cf.tls_cipher）。';

COMMENT ON COLUMN event_log.event_log.tls_ciphers_sha1 IS '[request] TLS 加密方式指紋：TLS 握手列的加密方式指紋（x-edge-tls-ciphers-sha1，cf.tls_client_ciphers_sha1）；同一支程式每次一樣。';

COMMENT ON COLUMN event_log.event_log.tls_extensions_sha1 IS '[request] TLS 擴充指紋：TLS 握手的擴充指紋（x-edge-tls-extensions-sha1，cf.tls_client_extensions_sha1）。';

COMMENT ON COLUMN event_log.event_log.tcp_rtt_ms IS '[request] TCP 來回時間：訪客到 Cloudflare 的 TCP 來回毫秒（x-edge-tcp-rtt，cf.timings.client_tcp_rtt_msec）。';

COMMENT ON COLUMN event_log.event_log.quic_rtt_ms IS '[request] QUIC 來回時間：訪客到 Cloudflare 的 QUIC 來回毫秒（x-edge-quic-rtt，cf.timings.client_quic_rtt_msec）。';

COMMENT ON COLUMN event_log.event_log.edge_http_version IS '[request] Cloudflare 連線 HTTP 版本：訪客到 Cloudflare 的 HTTP 版本（x-edge-http-version，http.request.version）。';

COMMENT ON COLUMN event_log.event_log.edge_time IS '[request] Cloudflare 接收時間：Cloudflare 收到的時間，毫秒（x-edge-time，http.request.timestamp.msec）。';

COMMENT ON COLUMN event_log.event_log.bot_score IS '[request] 機器人分數：機器人分數 1–99（x-edge-bot-score，cf.bot_management.score，企業方案）。';

COMMENT ON COLUMN event_log.event_log.ja3 IS '[request] JA3 指紋（x-edge-ja3，企業方案）。';

COMMENT ON COLUMN event_log.event_log.ja4 IS '[request] JA4 指紋（x-edge-ja4，企業方案）。';

COMMENT ON COLUMN event_log.event_log.verified_bot IS '[request] 已驗證爬蟲：是不是已驗證的爬蟲（x-edge-verified-bot，企業方案）。';

COMMENT ON COLUMN event_log.event_log.verified_bot_category IS '[request] 已驗證爬蟲種類：已驗證爬蟲的種類（x-edge-verified-bot-category，企業方案）。';

COMMENT ON COLUMN event_log.event_log.response_type IS '[request] 回應內容種類：站台回的內容種類（回應的 Content-Type），原樣存；沒有內容是空的。';

COMMENT ON COLUMN event_log.event_log.response_length IS '[request] 回應內容長度：站台回了幾個位元組。';

COMMENT ON COLUMN event_log.event_log.endpoint IS '[有請求的每一種] 站台功能：哪一支 API；站台程式裡的名稱，不照網址；沒對到是空的。';

COMMENT ON COLUMN event_log.event_log.blocked_by IS '[request][mail_in] 封鎖原因：被哪幾條擋（黑名單的理由、偵測規則的名稱，用「、」接）；沒被擋是空的。';

COMMENT ON COLUMN event_log.event_log.redirect_to IS '[request] 轉址位置：轉址轉到哪裡（Location）。';

COMMENT ON COLUMN event_log.event_log.kind IS '[每一種] 事件細項：這件事細分成哪一種；請求分成 request.page＝開頁、request.part＝頁面上的程式另外抓的、request.action＝動作、request.miss＝不存在的網址、request.lack＝從站台自己的頁面連過去卻不存在的網址、asset＝靜態檔；其他照 type。寫進來時由 event_log.weigh 填。';

COMMENT ON COLUMN event_log.event_log.new_device IS '[login][login_failed][login_blocked][device_request][join_request][device_add][device_join][device_refused][vault_open][request][error][change] 陌生裝置：是不是陌生裝置；這個人沒在這台裝置登入過；登入著做的事一定不是；沒登入的請求不知道是誰，是空的。[vault_open] 這台裝置以前沒打開過保險箱。寫進來時由 event_log.weigh 填。';

COMMENT ON COLUMN event_log.event_log.new_country IS '[有 employee_no 和 ip_address 的每一種] 新國家：是不是新國家；這個人從沒從這個國家登入過；不知道國家是空的。寫進來時由 event_log.weigh 填。';

COMMENT ON COLUMN event_log.event_log.from_cloud IS '[有 ip_address 的每一種] 雲端機房來源：是不是從雲端機房來的（ip_range 的 cloud 清單）；查不到是哪一家網路是空的。寫進來時由 event_log.weigh 填。';

COMMENT ON COLUMN event_log.event_log.role IS '[有 employee_no 的每一種] 人員角色：那個人的角色名稱，好幾個用「、」接。寫進來時由 event_log.weigh 填。';

COMMENT ON COLUMN event_log.event_log.result IS '[request][error][login][login_failed][login_blocked][device_request][join_request] 處理結果：做成或失敗；ok＝做成；failed＝失敗。';

COMMENT ON COLUMN event_log.event_log.reason IS '[request][login_failed][login_blocked] 失敗原因：失敗的原因；[request] 站台回的那句話；[login_failed] wrong＝沒登入過的裝置打錯、wrong_known＝登入過的裝置打錯、locked＝這時候只接受登入過的裝置；[login_blocked] blocked＝在黑名單上。';

COMMENT ON COLUMN event_log.event_log.fields IS '[有送內容的每一種] 表單內容：表單和 JSON 的內容；每一格的名稱對到它的值，同一個名稱送好幾個的是陣列，JSON 裡面的用「.」接（例 user.name）；不是表單也不是 JSON 的整段存在名稱是空字串的那一格。密碼、登入憑證、保險箱、私訊只記名稱，很長的只留前面一段。';

COMMENT ON COLUMN event_log.event_log.headers IS '[有請求的每一種][mail_in] 標頭內容：送來的每一個標頭（[mail_in] 是信上的）：名稱對到內容；cookie、登入憑證只記名稱，很長的只留前面一段。';

COMMENT ON COLUMN event_log.event_log.files IS '[有上傳檔的每一種] 上傳檔案：上傳的檔，一個一項；name＝檔名、type＝種類、size＝幾個位元組；檔案內容不記。';

COMMENT ON COLUMN event_log.event_log.body_bytes IS '[有請求的每一種] 實際內容長度：實際收到幾個位元組。';

COMMENT ON COLUMN event_log.event_log.cookie_names IS '[有請求的每一種] Cookie 名稱：帶了哪幾個 cookie，只有名稱。';

COMMENT ON COLUMN event_log.event_log.sender IS '[mail_in][mail_out] 寄件人信箱：寄件人的信箱。';

COMMENT ON COLUMN event_log.event_log.reply_to IS '[mail_in] 回覆信箱：回信會寄到哪裡（Reply-To），好幾個用「, 」接；沒寫是空的。';

COMMENT ON COLUMN event_log.event_log.subject IS '[mail_in][mail_out] 信件主旨：信的主旨。';

COMMENT ON COLUMN event_log.event_log.links IS '[mail_in] 信件連結：信裡的每一個連結。';

COMMENT ON COLUMN event_log.event_log.attachments IS '[mail_in][mail_out] 信件附件：附件，一個一項；name＝檔名、type＝種類、size＝幾個位元組；檔案內容不記。';

COMMENT ON COLUMN event_log.event_log.sender_check IS '[mail_in] 寄件人驗證結果：寄件人驗證過不過；收信的伺服器寫在信上的結果（SPF、DKIM、DMARC），原樣存；信上沒寫是空的。';

COMMENT ON COLUMN event_log.event_log.sender_host IS '[mail_in] 寄件主機：從哪台主機寄來；信上沒寫是空的。';

COMMENT ON COLUMN event_log.event_log.recipient_count IS '[mail_out] 收件人數：寄給幾個人（收件者、副本、密件副本合起來）。';

COMMENT ON COLUMN event_log.event_log.matched IS '[每一種] 符合哪幾條偵測規則的條件（detection_rule.id），寫進來時拿整份內容比出來的；沒有是空陣列。';

COMMENT ON COLUMN event_log.event_log.block_id IS '[request][login_failed][login_blocked][mail_in] 黑名單編號：被黑名單的哪一筆擋下（block_list.id）；不是被黑名單擋的是空的。';

COMMENT ON COLUMN event_log.event_log.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE event_log.event_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON event_log.event_log USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE ON TABLE event_log.event_log TO kunigo;

GRANT SELECT, INSERT ON TABLE event_log.event_log TO mailjob;

GRANT SELECT, INSERT ON TABLE event_log.event_log TO edgejob;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA event_log TO kunigo, mailjob, edgejob;

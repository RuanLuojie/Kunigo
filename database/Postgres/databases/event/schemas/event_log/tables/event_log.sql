-- id 由 event 自己編號，不掛進來；site 在這一頭照這一頭連線的 Application Name 填
CREATE TABLE event_log.event_log (
    id bigint NOT NULL,
    type character varying(20) NOT NULL,
    site character varying(20) DEFAULT NULLIF(current_setting('application_name'::text), ''::text) NOT NULL,
    employee_no character varying(40),
    target character varying(255),
    ip_address inet,
    country character(2),
    user_agent text,
    method character varying(10),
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
    fetch_dest character varying(20),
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
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE event_log.event_log IS '發生過的事：一件一列，只新增不改寫，全部留著。信任度（是不是新裝置、新網段、新國家、登入多久、最近改過什麼）與最後登入都由 view 從這裡算。';

COMMENT ON COLUMN event_log.event_log.id IS '編號。';

COMMENT ON COLUMN event_log.event_log.type IS 'request＝一次請求（細分成哪一種由 vw_event_log 的 kind 算）；login＝登入成功；login_failed＝登入失敗；device_request＝新裝置密碼通過、等已登入的裝置核准；join_request＝新裝置密碼通過、要輸入加入碼（還沒有任何一台裝置）；device_add＝已登入的裝置核准一台新裝置；device_join＝用加入碼加入第一台裝置；device_reject＝核准時選錯數字或按了不是我；device_revoke＝撤銷一台裝置；logout_all＝登出所有裝置；mcp_grant＝授權一個 Claude 連線；mcp_revoke＝撤銷一個 Claude 連線；step_up＝再驗證一次成功；account_change＝改了帳號的敏感資料；vault_unlock＝解鎖密碼庫；vault_reveal＝顯示或複製一項密碼；form_submit＝送出一張表單（例 官網洽詢、註冊）；login_leaked＝密碼正確但曾在外洩資料中出現而停止登入；login_blocked＝帳號、信箱或信箱的網域在黑名單上而不放行（不算登入失敗）；error＝沒被接住的錯誤；change＝在站台的畫面上做了一次新增、修改、刪除、復原（畫面上的紀錄，由 vw_change 攤開）。';

COMMENT ON COLUMN event_log.event_log.site IS '發生在哪個站台：web、line、landing、mail。由資料庫從連線的 Application Name 填，站台不送。';

COMMENT ON COLUMN event_log.event_log.employee_no IS '當時是誰，存人員的 AD；沒登入是空的。[login_failed] 被嘗試的信箱是現有帳號時，記那個帳號。';

COMMENT ON COLUMN event_log.event_log.target IS '這件事動到的對象：[login_failed] 嘗試登入的信箱；[account_change] 改的欄位（email、phone、passkey、password）；[vault_reveal] 密碼庫的哪一項；[form_submit] 表單上填的信箱（照網域判定時取 @ 後面）；[change] 改的那一筆當時的名稱。';

COMMENT ON COLUMN event_log.event_log.ip_address IS '來源位址；經 Cloudflare 時是 CF-Connecting-IP 帶來的訪客位址。';

COMMENT ON COLUMN event_log.event_log.country IS '來源國家（ISO 兩碼），Cloudflare 的 CF-IPCountry 帶來的。';

COMMENT ON COLUMN event_log.event_log.user_agent IS '用戶端送來的裝置字串，原樣存。';

COMMENT ON COLUMN event_log.event_log.method IS '請求的方法。';

COMMENT ON COLUMN event_log.event_log.path IS '請求的路徑；常駐服務的錯誤是哪一輪工作。';

COMMENT ON COLUMN event_log.event_log.query IS '[request] 網址「?」後面那段（不含「?」），照送來的原樣；沒有是空的。偵測規則看請求內容時用。';

COMMENT ON COLUMN event_log.event_log.status_code IS '回給用戶端的狀態碼。';

COMMENT ON COLUMN event_log.event_log.duration_ms IS '從收到到回完花了幾毫秒。';

COMMENT ON COLUMN event_log.event_log.trace_id IS '同一次請求的識別碼；請求與它引起的錯誤、敏感動作用它串起來。';

COMMENT ON COLUMN event_log.event_log.function_name IS '[error] 出錯的函式，完整簽章。';

COMMENT ON COLUMN event_log.event_log.message IS '[error] 錯誤訊息；[account_change] 舊值與新值，只留頭尾（例 a***@example.com → b***@example.org）；[login_leaked] 外洩次數（Have I Been Pwned）；[change] JSON：page 是哪一頁、no 是那一筆的編號、action 是 create、update、delete、restore、changes 是改了的每一個欄位（name、from、to）。';

COMMENT ON COLUMN event_log.event_log.stack_trace IS '[error] 呼叫堆疊。';

COMMENT ON COLUMN event_log.event_log.device IS '[login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 那一次登入（票）的編號；[logout_all] 那一筆登出所有裝置的編號；[device_revoke] 裝置證編號；[mcp_grant][mcp_revoke] Claude 連線編號。';

COMMENT ON COLUMN event_log.event_log.device_name IS '[login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 那一次登入的裝置名稱（我的裝置列表上的名稱），安全信的「裝置」照它寫。';

COMMENT ON COLUMN event_log.event_log.notice_token IS '[login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 安全信「不是我」連結的權杖（那一次登入的登出所有裝置權杖）。';

COMMENT ON COLUMN event_log.event_log.created_at IS '發生的時刻。';

COMMENT ON COLUMN event_log.event_log.updated_at IS '最後一次改動的時刻；紀錄不改寫，與發生的時刻相同。';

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

CREATE INDEX event_log_employee_country ON event_log.event_log USING btree (employee_no, country, created_at);

CREATE INDEX event_log_employee_created ON event_log.event_log USING btree (employee_no, created_at DESC);

-- 判斷「這個人的這個裝置、國家第一次出現在什麼時候」用
CREATE INDEX event_log_employee_device ON event_log.event_log USING btree (employee_no, user_agent, created_at);

-- 允許裝置、未知裝置的登入失敗次數用
CREATE INDEX event_log_employee_type_device ON event_log.event_log USING btree (employee_no, type, device);

CREATE INDEX event_log_ip ON event_log.event_log USING btree (ip_address);

CREATE INDEX event_log_target_created ON event_log.event_log USING btree (target, created_at DESC);

CREATE INDEX event_log_trace ON event_log.event_log USING btree (trace_id);

CREATE INDEX event_log_type_created ON event_log.event_log USING btree (type, created_at DESC);

-- 黑名單判定：event_log 每新增一件就照規則判定一次
CREATE TRIGGER event_log_judge AFTER INSERT ON event_log.event_log FOR EACH ROW EXECUTE FUNCTION event_log.judge_event();

COMMENT ON COLUMN event_log.event_log.fetch_dest IS '[request] 瀏覽器送來的 Sec-Fetch-Dest，原樣存（例 document＝直接打開的頁、empty＝頁面上的程式抓的、style、script、image）；沒送是空的。';

COMMENT ON COLUMN event_log.event_log.host IS '[request] 打的網域（Host），原樣存。';

COMMENT ON COLUMN event_log.event_log.http_version IS '[request] 送到站台的 HTTP 版本（例 HTTP/1.1、HTTP/2）。';

COMMENT ON COLUMN event_log.event_log.client_port IS '[request] 連到站台的那一端的 port；經通道時是通道的 port。';

COMMENT ON COLUMN event_log.event_log.scheme IS '[request] 訪客連進來用 http 還是 https（經 Cloudflare 時照它送的 X-Forwarded-Proto）。';

COMMENT ON COLUMN event_log.event_log.fetch_mode IS '[request] 瀏覽器送來的 Sec-Fetch-Mode，原樣存（navigate＝換頁、no-cors＝頁面帶的檔、cors＝頁面上的程式抓的）。';

COMMENT ON COLUMN event_log.event_log.fetch_site IS '[request] 瀏覽器送來的 Sec-Fetch-Site，原樣存（none＝自己打網址、same-origin＝站內、same-site、cross-site＝別的網站）。';

COMMENT ON COLUMN event_log.event_log.fetch_user IS '[request] 瀏覽器送來的 Sec-Fetch-User，原樣存（?1＝使用者點了才發生）。';

COMMENT ON COLUMN event_log.event_log.referer IS '[request] 從哪一頁來（Referer），原樣存。';

COMMENT ON COLUMN event_log.event_log.origin IS '[request] 表單、程式從哪個網站送來（Origin），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept IS '[request] 要的格式（Accept），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept_language IS '[request] 語言（Accept-Language），原樣存。';

COMMENT ON COLUMN event_log.event_log.accept_encoding IS '[request] 接受的壓縮（Accept-Encoding），原樣存。';

COMMENT ON COLUMN event_log.event_log.request_type IS '[request] 送來的內容種類（請求的 Content-Type），原樣存；內容本身不記。';

COMMENT ON COLUMN event_log.event_log.request_length IS '[request] 送來的內容有幾個位元組（Content-Length）。';

COMMENT ON COLUMN event_log.event_log.cache_control IS '[request] Cache-Control，原樣存（例 max-age=0＝按了重新整理）。';

COMMENT ON COLUMN event_log.event_log.if_none_match IS '[request] If-None-Match（快取比對），原樣存。';

COMMENT ON COLUMN event_log.event_log.if_modified_since IS '[request] If-Modified-Since（快取比對），原樣存。';

COMMENT ON COLUMN event_log.event_log.range IS '[request] Range（只要檔案的一段），原樣存。';

COMMENT ON COLUMN event_log.event_log.sec_purpose IS '[request] Sec-Purpose（例 prefetch＝預先載入），原樣存。';

COMMENT ON COLUMN event_log.event_log.priority IS '[request] Priority（優先順序），原樣存。';

COMMENT ON COLUMN event_log.event_log.gpc IS '[request] Sec-GPC（請不要賣或分享我的資料），原樣存。';

COMMENT ON COLUMN event_log.event_log.dnt IS '[request] DNT（請不要追蹤我），原樣存。';

COMMENT ON COLUMN event_log.event_log.has_cookie IS '[request] 有沒有帶 cookie；cookie 是登入的票，內容不記。';

COMMENT ON COLUMN event_log.event_log.ua_brands IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 瀏覽器（Sec-CH-UA），原樣存。';

COMMENT ON COLUMN event_log.event_log.ua_full_version IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 瀏覽器完整版本（Sec-CH-UA-Full-Version-List），原樣存。';

COMMENT ON COLUMN event_log.event_log.platform IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 作業系統（Sec-CH-UA-Platform），原樣存。';

COMMENT ON COLUMN event_log.event_log.platform_version IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 作業系統版本（Sec-CH-UA-Platform-Version），原樣存。';

COMMENT ON COLUMN event_log.event_log.mobile IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 是不是手機（Sec-CH-UA-Mobile，?1＝是），原樣存。';

COMMENT ON COLUMN event_log.event_log.model IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 手機型號（Sec-CH-UA-Model），原樣存。';

COMMENT ON COLUMN event_log.event_log.arch IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] CPU 架構（Sec-CH-UA-Arch），原樣存。';

COMMENT ON COLUMN event_log.event_log.bitness IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 32 或 64 位元（Sec-CH-UA-Bitness），原樣存。';

COMMENT ON COLUMN event_log.event_log.viewport_width IS '[request] 視窗寬度（Sec-CH-Viewport-Width），原樣存。';

COMMENT ON COLUMN event_log.event_log.dpr IS '[request] 像素比（Sec-CH-DPR），原樣存。';

COMMENT ON COLUMN event_log.event_log.device_memory IS '[request] 裝置記憶體 GB（Sec-CH-Device-Memory），原樣存。';

COMMENT ON COLUMN event_log.event_log.ect IS '[request] 網路速度等級（ECT，例 4g），原樣存。';

COMMENT ON COLUMN event_log.event_log.rtt IS '[request] 瀏覽器估的網路來回毫秒（RTT），原樣存。';

COMMENT ON COLUMN event_log.event_log.downlink IS '[request] 瀏覽器估的下載 Mbps（Downlink），原樣存。';

COMMENT ON COLUMN event_log.event_log.save_data IS '[request] 省流量模式（Save-Data），原樣存。';

COMMENT ON COLUMN event_log.event_log.color_scheme IS '[request] 深色或淺色（Sec-CH-Prefers-Color-Scheme），原樣存。';

COMMENT ON COLUMN event_log.event_log.reduced_motion IS '[request] 減少動畫（Sec-CH-Prefers-Reduced-Motion），原樣存。';

COMMENT ON COLUMN event_log.event_log.cf_ray IS '[request] Cloudflare 的 Ray 編號，結尾三碼是機房；未經 Cloudflare 是空的。';

COMMENT ON COLUMN event_log.event_log.city IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 城市（Cloudflare 的 cf-ipcity）。';

COMMENT ON COLUMN event_log.event_log.region IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 地區（cf-region）。';

COMMENT ON COLUMN event_log.event_log.region_code IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 地區代碼（cf-region-code）。';

COMMENT ON COLUMN event_log.event_log.postal_code IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 郵遞區號（cf-postal-code）。';

COMMENT ON COLUMN event_log.event_log.metro_code IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 都會區代碼（cf-metro-code）。';

COMMENT ON COLUMN event_log.event_log.continent IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 洲（cf-ipcontinent）。';

COMMENT ON COLUMN event_log.event_log.latitude IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 緯度（cf-iplatitude）。';

COMMENT ON COLUMN event_log.event_log.longitude IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 經度（cf-iplongitude）。';

COMMENT ON COLUMN event_log.event_log.timezone IS '[request][login][login_failed][login_leaked][login_blocked][device_request][join_request][device_add][device_join] 時區（cf-timezone）。';

COMMENT ON COLUMN event_log.event_log.is_eu IS '[request] 是不是在歐盟（Cloudflare 規則送的 x-edge-is-eu，ip.src.is_in_european_union）。';

COMMENT ON COLUMN event_log.event_log.asn IS '[request] 哪一家電信、機房的網路編號（x-edge-asn，ip.src.asnum）。';

COMMENT ON COLUMN event_log.event_log.tls_version IS '[request] 訪客到 Cloudflare 的 TLS 版本（x-edge-tls-version，cf.tls_version）。';

COMMENT ON COLUMN event_log.event_log.tls_cipher IS '[request] TLS 加密方式（x-edge-tls-cipher，cf.tls_cipher）。';

COMMENT ON COLUMN event_log.event_log.tls_ciphers_sha1 IS '[request] TLS 握手列的加密方式指紋（x-edge-tls-ciphers-sha1，cf.tls_client_ciphers_sha1）；同一支程式每次一樣。';

COMMENT ON COLUMN event_log.event_log.tls_extensions_sha1 IS '[request] TLS 握手的擴充指紋（x-edge-tls-extensions-sha1，cf.tls_client_extensions_sha1）。';

COMMENT ON COLUMN event_log.event_log.tcp_rtt_ms IS '[request] 訪客到 Cloudflare 的 TCP 來回毫秒（x-edge-tcp-rtt，cf.timings.client_tcp_rtt_msec）。';

COMMENT ON COLUMN event_log.event_log.quic_rtt_ms IS '[request] 訪客到 Cloudflare 的 QUIC 來回毫秒（x-edge-quic-rtt，cf.timings.client_quic_rtt_msec）。';

COMMENT ON COLUMN event_log.event_log.edge_http_version IS '[request] 訪客到 Cloudflare 的 HTTP 版本（x-edge-http-version，http.request.version）。';

COMMENT ON COLUMN event_log.event_log.edge_time IS '[request] Cloudflare 收到的時間，毫秒（x-edge-time，http.request.timestamp.msec）。';

COMMENT ON COLUMN event_log.event_log.bot_score IS '[request] 機器人分數 1–99（x-edge-bot-score，cf.bot_management.score，企業方案）。';

COMMENT ON COLUMN event_log.event_log.ja3 IS '[request] JA3 指紋（x-edge-ja3，企業方案）。';

COMMENT ON COLUMN event_log.event_log.ja4 IS '[request] JA4 指紋（x-edge-ja4，企業方案）。';

COMMENT ON COLUMN event_log.event_log.verified_bot IS '[request] 是不是已驗證的爬蟲（x-edge-verified-bot，企業方案）。';

COMMENT ON COLUMN event_log.event_log.verified_bot_category IS '[request] 已驗證爬蟲的種類（x-edge-verified-bot-category，企業方案）。';

COMMENT ON COLUMN event_log.event_log.response_type IS '[request] 站台回的內容種類（回應的 Content-Type），原樣存；沒有內容是空的。';

COMMENT ON COLUMN event_log.event_log.response_length IS '[request] 站台回了幾個位元組。';

COMMENT ON COLUMN event_log.event_log.endpoint IS '[request] 對到站台的哪一個功能（路由的名稱）；沒對到是空的。';

COMMENT ON COLUMN event_log.event_log.blocked_by IS '[request] 被哪幾條擋（黑名單的理由、偵測規則的名稱，用「、」接）；沒被擋是空的。';

COMMENT ON COLUMN event_log.event_log.redirect_to IS '[request] 轉址轉到哪裡（Location）。';

COMMENT ON COLUMN event_log.event_log.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE event_log.event_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON event_log.event_log USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE event_log.event_log TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA event_log TO kunigo;

-- 一次請求是哪一種：照站台記下的事實依序看，第一條成立的就是
-- 1. 回 404（站台上沒有這個網址）→ request.miss
-- 2. 沒被擋、回的內容是靜態檔的種類（CSS、JS、圖片、字型、網站資訊檔）→ asset
-- 3. 方法不是 GET、HEAD（送出、儲存這類會改東西的）→ request.action
-- 4. 瀏覽器說是頁面上的程式抓的（Sec-Fetch-Dest 是 empty）→ request.part
-- 5. 其他 → request.page
-- 不是請求的事件照原本的種類；回的內容種類由站台決定，用戶端改不了，所以靠它分出靜態檔，頁面不會被假裝成靜態檔而不被算
CREATE FUNCTION event_log.request_kind(type text, method text, status_code integer, fetch_dest text, response_type text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT CASE
        WHEN type <> 'request' THEN type
        WHEN status_code = 404 THEN 'request.miss'
        WHEN status_code < 400 AND lower(response_type) ~ '^(text/css|text/javascript|application/javascript|image/|font/|application/manifest\+json)' THEN 'asset'
        WHEN upper(method) NOT IN ('GET', 'HEAD') THEN 'request.action'
        WHEN lower(fetch_dest) = 'empty' THEN 'request.part'
        ELSE 'request.page'
    END;
$$;

COMMENT ON FUNCTION event_log.request_kind(text, text, integer, text, text) IS '事件的種類：請求照狀態碼、回的內容種類、方法、Sec-Fetch-Dest 分成 request.miss、asset、request.action、request.part、request.page；不是請求的照原本的 type。偵測規則與 vw_event_log 都照它。';

GRANT EXECUTE ON FUNCTION event_log.request_kind(text, text, integer, text, text) TO kunigo;

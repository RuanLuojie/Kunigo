-- 請求的一段（網址路徑、「?」後面那段、瀏覽器識別字）原樣或解開網址編碼一次之後，包含規則那段字就算中，不分大小寫；
-- Cloudflare 那一條規則照同一種比法（vw_block_edge 的 detect）
CREATE FUNCTION detection_rule.contains(value text, pattern text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE(position(lower(pattern) IN lower(value)) > 0 OR position(lower(pattern) IN lower(detection_rule.url_decode(value))) > 0, false);
$$;

COMMENT ON FUNCTION detection_rule.contains(value text, pattern text) IS '偵測規則比對請求內容：原樣或解開網址編碼一次後包含那段字（不分大小寫）；值是空的不算中。';

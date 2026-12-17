-- 站台每個請求處理之前問一次：這個請求中了哪幾條「看內容」、要擋的規則；中了站台就回 403。
-- facts 是站台在處理之前就知道的每一欄（欄名同 event_log），規則指的那一欄原樣或解開編碼一次包含那段字就中；
-- 狀態碼、回的內容這類處理完才有的欄，這裡是空的，由寫進 event_log 之後的 judge_event 判定。
-- 只回答，不寫黑名單：站台之後照樣把這個請求寫進 event_log，由 judge_event 照同一張表寫進黑名單
CREATE FUNCTION detection_rule.match_request(facts jsonb) RETURNS TABLE (id integer, title character varying)
    LANGUAGE sql STABLE
    AS $$
    SELECT r.id, r.title
      FROM detection_rule.detection_rule AS r
     WHERE r.is_active AND (r.type)::text = 'content' AND r.blocks AND (r.event_type)::text = 'request'
       AND detection_rule.contains(facts ->> (r.field)::text, r.pattern)
     ORDER BY r.id;
$$;

COMMENT ON FUNCTION detection_rule.match_request(jsonb) IS '請求處理之前的比對：中了的 content 規則（要擋的）；站台中了就回 403。facts 是這次請求處理之前就知道的每一欄。';

GRANT EXECUTE ON FUNCTION detection_rule.match_request(jsonb) TO kunigo;

-- 收下一件事：補齊算得出來的，拿整份內容比對規則，再蓋住不能記的
CREATE OR REPLACE FUNCTION event_log.take_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    facts jsonb;
    is_first boolean;
BEGIN
    NEW.id := COALESCE(NEW.id, nextval('event_log.event_log_id_seq'));
    NEW.created_at := COALESCE(NEW.created_at, now());
    NEW.updated_at := COALESCE(NEW.updated_at, now());
    facts := to_jsonb(NEW) || event_log.weigh(to_jsonb(NEW));
    IF NEW.blocked_by IS NOT NULL OR (NEW.type)::text = 'login_blocked' OR NEW.reason = 'locked' THEN
        SELECT min(h.block_id), bool_or(detection_count.count_blocked(h.block_id)) INTO NEW.block_id, is_first FROM block_list.holds(facts) AS h;
        IF (NEW.type)::text IN ('request', 'mail_in') AND NOT is_first THEN
            RETURN NULL;
        END IF;
    END IF;
    facts := (SELECT jsonb_object_agg(c.key, CASE
                   WHEN c.key IN ('message', 'stack_trace') THEN c.value
                   WHEN jsonb_typeof(c.value) = 'string' THEN to_jsonb(left(event_log.clip(c.value #>> '{}'), CASE c.key WHEN 'user_agent' THEN 500 ELSE 2000 END))
                   WHEN jsonb_typeof(c.value) = 'array' THEN event_log.some_of(c.value)
                   WHEN jsonb_typeof(c.value) = 'object' THEN (
                       SELECT COALESCE(jsonb_object_agg(k.key, k.value), '{}')
                         FROM (SELECT s.key, s.value, sum(length((s.value)::text)) OVER (ORDER BY s.seat) - length((s.value)::text) AS before
                                 FROM (SELECT left(f.key, 200) AS key, f.seat, CASE
                                                  WHEN f.key ~* '(password|passwd|secret|token|cipher|credential|cookie|authorization|sealed|(^|[._-])(code|again|key|iv|salt|mark)$)'
                                                    OR (c.key = 'fields' AND (facts ->> 'endpoint' ~ '\.(Messenger|Vault)[A-Za-z]*Controller\.' OR (f.key = '' AND f.value #>> '{}' ~* '(password|secret|token)'))) THEN '"***"'
                                                  WHEN jsonb_typeof(f.value) = 'array' THEN event_log.some_of(f.value)
                                                  WHEN jsonb_typeof(f.value) = 'string' THEN to_jsonb(event_log.clip(f.value #>> '{}'))
                                                  ELSE f.value END AS value
                                         FROM (SELECT o.key, o.value, o.seat FROM jsonb_each(c.value) WITH ORDINALITY AS o(key, value, seat) LIMIT 200) AS f) AS s) AS k
                        WHERE k.before < 20000)
                   ELSE c.value END)
          FROM jsonb_each(facts) AS c) || jsonb_build_object(
        'block_id', NEW.block_id,
        'matched', ARRAY(SELECT h.hits FROM (SELECT detection_rule.hits((SELECT jsonb_object_agg(r.id, r.parsed) FROM detection_rule.vw_detection_rule AS r), facts)) AS h ORDER BY 1));
    NEW := jsonb_populate_record(NEW, facts);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION event_log.take_event() IS '寫進 event_log 之前：照 event_log.weigh 補上國家、網路編號、種類、角色、陌生裝置、新國家、雲端機房；黑名單擋下的，在那一筆加一次，擋著的期間第二個以後的請求、寄來的信不多一列；拿還沒蓋住的整份內容比對每一條規則，符合的編號記在 matched；最後蓋住不能記的：表單、標頭裡名稱是密碼、權杖、金鑰、代碼、cookie 這類的，和保險箱、私訊送來的每一格，值換成 ***，名稱留著；字只留前面一段，一欄最多 200 項、合起來滿 20,000 個字為止。';

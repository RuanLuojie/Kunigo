-- 收短一串：很多項的只留前面幾項
CREATE OR REPLACE FUNCTION event_log.some_of(list jsonb) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE(jsonb_agg(k.one ORDER BY k.seat), '[]')
      FROM (SELECT s.one, s.seat, sum(length((s.one)::text)) OVER (ORDER BY s.seat) - length((s.one)::text) AS before
              FROM (SELECT CASE jsonb_typeof(a.one) WHEN 'string' THEN to_jsonb(event_log.clip(a.one #>> '{}')) ELSE a.one END AS one, a.seat
                      FROM (SELECT i.one, i.seat FROM jsonb_array_elements(list) WITH ORDINALITY AS i(one, seat) LIMIT 200) AS a) AS s) AS k
     WHERE k.before < 20000;
$$;

COMMENT ON FUNCTION event_log.some_of(jsonb) IS '一串留在紀錄上的那幾項：前 200 項，合起來滿 20,000 個字為止；每一項的字照 event_log.clip 收短。';

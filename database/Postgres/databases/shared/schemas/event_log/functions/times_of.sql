-- 一種事在什麼時候發生過幾次：監控台畫長條圖用
CREATE OR REPLACE FUNCTION event_log.times_of(kind text, since timestamp with time zone) RETURNS TABLE(at timestamp with time zone, amount integer)
    LANGUAGE sql STABLE
    AS $$
    SELECT c.slot, c.amount FROM detection_count.vw_detection_count AS c WHERE times_of.kind = 'blocked' AND (c.type)::text = 'blocked' AND c.slot > times_of.since
    UNION ALL
    SELECT e.created_at, 1 FROM event_log.event_log AS e WHERE times_of.kind = 'blocked' AND (e.type)::text = 'request' AND e.blocked_by IS NOT NULL AND e.block_id IS NULL AND e.created_at > times_of.since
    UNION ALL
    SELECT e.created_at, 1 FROM event_log.event_log AS e WHERE times_of.kind = 'failed' AND (e.type)::text = 'login_failed' AND e.created_at > times_of.since;
$$;

COMMENT ON FUNCTION event_log.times_of(text, timestamp with time zone) IS 'since 之後每發生一次一列，amount 是幾次；kind：blocked＝被擋下的（黑名單擋著的每 5 分鐘一列），failed＝登入失敗，別的沒有。';

-- 這個請求要不要擋：站台處理每一個請求之前問一次，讓黑名單上的來源和中了規則的內容進不來
CREATE OR REPLACE FUNCTION block_list.stopped(visit jsonb) RETURNS TABLE(reason text)
    LANGUAGE sql STABLE
    AS $$
    WITH seen AS MATERIALIZED (
        SELECT f.facts || event_log.weigh(f.facts) AS facts FROM (SELECT visit || '{"type": "request"}' AS facts) AS f
    ), rules AS MATERIALIZED (
        SELECT r.id, r.title, r.parsed FROM detection_rule.vw_detection_rule AS r WHERE r.blocks AND r.max_count = 1 AND NOT r.new_device_only
    )
    SELECT h.reason FROM seen AS s CROSS JOIN LATERAL block_list.holds(s.facts) AS h WHERE NOT h.new_device_only
    UNION ALL
    SELECT (r.title)::text
      FROM seen AS s
     CROSS JOIN LATERAL detection_rule.hits((SELECT jsonb_object_agg(r.id, r.parsed) FROM rules AS r), s.facts) AS h(id)
      JOIN rules AS r ON r.id = h.id;
$$;

COMMENT ON FUNCTION block_list.stopped(jsonb) IS '一個請求被擋的每一個理由，沒有列就是不擋：黑名單上現在擋著的，和中了滿 1 次就擋的規則。visit 是這次請求處理之前就知道的每一項（event_log 的欄名對到值）。';

GRANT EXECUTE ON FUNCTION block_list.stopped(jsonb) TO kunigo;

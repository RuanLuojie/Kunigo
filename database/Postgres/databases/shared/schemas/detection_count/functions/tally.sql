-- 數到第幾次：一條規則對同一個對象，到這一次為止滿了幾次
CREATE OR REPLACE FUNCTION detection_count.tally(hit bigint) RETURNS TABLE(n bigint, own bigint, is_new boolean)
    LANGUAGE sql STABLE ROWS 1
    AS $$
    SELECT count(*) FILTER (WHERE s.counts),
           count(*) FILTER (WHERE s.counts AND s.is_own),
           COALESCE(bool_or(s.id = tally.hit AND s.same = 1), false)
      FROM (SELECT c.id,
                   c.source = h.source AND c.created_at > l.lifted_at AS is_own,
                   NOT c.clears AND c.id > COALESCE(max(c.id) FILTER (WHERE c.clears) OVER (PARTITION BY c.item), 0)
                       AND row_number() OVER (PARTITION BY COALESCE(c.item, c.trace_id, (c.id)::text) ORDER BY c.id DESC) = 1 AS counts,
                   count(*) OVER (PARTITION BY COALESCE(c.item, c.trace_id, (c.id)::text)) AS same
              FROM detection_count.detection_count AS h
              JOIN detection_rule.vw_detection_rule AS r ON r.id = h.rule_id
              JOIN event_log.event_log AS e ON e.id = h.event_id
             CROSS JOIN LATERAL (SELECT COALESCE(block_list.lifted_at(CASE WHEN r.block_by IS NULL THEN event_log.block_type((e.type)::text, (r.group_by)::text) WHEN h.source ~ '/' THEN 'network' ELSE 'ip' END, h.source), '-infinity') AS lifted_at) AS l
              JOIN detection_count.detection_count AS c ON (c.type)::text = 'hit' AND c.rule_id = h.rule_id AND c.value = h.value AND c.id <= h.id
                   AND c.created_at > h.created_at - make_interval(secs => r.window_seconds) AND c.created_at > r.updated_at
                   AND (r.block_by IS NOT NULL OR c.created_at > l.lifted_at)
             WHERE h.id = tally.hit) AS s;
$$;

COMMENT ON FUNCTION detection_count.tally(bigint) IS '到 hit 這一列（detection_count.id）為止，那條規則對同一個對象在時間裡數到第幾次（n），其中會被擋的那個對象自己幾次（own），這一次有沒有多數一個（is_new）。同一次請求只算一次；數幾個不同的，同一個只算一次；歸零的事、黑名單解除、規則改過之前的都不算。';

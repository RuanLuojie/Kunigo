-- 存之前先看會擋到誰：還沒存的規則拿過去 24 小時的紀錄比一次
CREATE OR REPLACE FUNCTION detection_rule.preview(rule integer, condition text, group_by text, window_seconds integer, max_count integer, blocks boolean, notice text) RETURNS TABLE(kind text, total bigint, at_text text, ip_text text, who_text text, api_text text, value_text text, people_text text)
    LANGUAGE plpgsql STABLE
    AS $$
#variable_conflict use_column
DECLARE
    parsed jsonb := jsonb_build_object('0', detection_rule.parse(preview.condition));
    r detection_rule.detection_rule;
BEGIN
    SELECT o.* INTO r FROM detection_rule.detection_rule AS o WHERE o.id = preview.rule AND (o.group_by)::text = preview.group_by;
    RETURN QUERY
    WITH seen AS MATERIALIZED (
        SELECT e.id, e.created_at, e.ip_address, e.employee_no, e.endpoint, e.path, e.trace_id,
               concat_ws(' ', event_log.source_of(v.facts, preview.group_by, CASE WHEN r.ipv6_prefix IS NULL THEN COALESCE(r.ipv4_prefix, 24) ELSE r.ipv4_prefix END, CASE WHEN r.ipv4_prefix IS NULL THEN COALESCE(r.ipv6_prefix, 64) ELSE r.ipv6_prefix END),
                         CASE WHEN r.split_by = 'employee_no' THEN e.employee_no END) AS value,
               CASE r.count_by WHEN 'target' THEN lower((e.target)::text) WHEN 'path' THEN lower((e.path)::text) END AS item,
               event_log.source_of(v.facts, CASE WHEN r.block_by IS NULL THEN preview.group_by WHEN family(e.ip_address) = 6 THEN 'network' ELSE 'ip' END, COALESCE(r.ipv4_prefix, 24), COALESCE(r.ipv6_prefix, 64)) AS source,
               event_log.block_type((e.type)::text, preview.group_by) AS block_type
          FROM event_log.event_log AS e
         CROSS JOIN LATERAL (SELECT to_jsonb(e) AS facts) AS v
         WHERE e.created_at > now() - interval '24 hours' AND (preview.max_count = 1 OR e.blocked_by IS NULL)
           AND EXISTS (SELECT 1 FROM detection_rule.hits(parsed, v.facts))
    ), counted AS (
        SELECT DISTINCT ON (COALESCE(s.trace_id, (s.id)::text), s.value) s.* FROM seen AS s WHERE s.value <> '' AND (r.count_by IS NULL OR s.item IS NOT NULL) ORDER BY COALESCE(s.trace_id, (s.id)::text), s.value, s.id
    ), ranked AS (
        SELECT c.*, lag(c.created_at, preview.max_count - 1) OVER (PARTITION BY c.value ORDER BY c.id) AS first_at FROM counted AS c
    ), full_up AS (
        SELECT DISTINCT c.source, c.block_type
          FROM ranked AS c
         WHERE (preview.blocks OR preview.notice IS NULL) AND c.source IS NOT NULL AND c.block_type IS NOT NULL
           AND c.first_at > c.created_at - make_interval(secs => preview.window_seconds)
           AND (r.count_by IS NULL OR preview.max_count <= (SELECT count(DISTINCT o.item) FROM counted AS o WHERE o.value = c.value AND o.id <= c.id AND o.created_at > c.created_at - make_interval(secs => preview.window_seconds)))
           AND NOT (preview.group_by IN ('ip', 'network', 'asn') AND ip_range.is_ours(c.ip_address))
    ), people AS MATERIALIZED (
        SELECT p.employee_no, p.name, p.email FROM principal.vw_principal AS p WHERE p.type = 'user'
    ), used AS MATERIALIZED (
        SELECT event_log.source_of(v.facts, CASE WHEN r.block_by IS NULL THEN preview.group_by WHEN family(e.ip_address) = 6 THEN 'network' ELSE 'ip' END, COALESCE(r.ipv4_prefix, 24), COALESCE(r.ipv6_prefix, 64)) AS source, e.employee_no
          FROM event_log.event_log AS e
         CROSS JOIN LATERAL (SELECT jsonb_build_object('ip_address', e.ip_address, 'employee_no', e.employee_no, 'target', e.target, 'country', e.country, 'user_agent', e.user_agent, 'path', e.path, 'asn', e.asn) AS facts) AS v
         WHERE e.created_at > now() - interval '24 hours' AND e.employee_no IS NOT NULL AND e.type IN ('request', 'login') AND EXISTS (SELECT 1 FROM full_up)
         GROUP BY 1, 2
    )
    (SELECT 'event', count(*) OVER (), to_char(s.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI:SS'), host(s.ip_address), COALESCE((SELECT p.name FROM people AS p WHERE p.employee_no = s.employee_no), s.employee_no)::text,
            COALESCE((SELECT c.name FROM detection_rule.choices() AS c WHERE c.kind = 'api' AND s.endpoint LIKE '%' || c.code || '%' LIMIT 1), substring(s.endpoint FROM '([A-Za-z]+)Controller\.') || '/' || substring(s.endpoint FROM 'Controller\.([A-Za-z]+)'), s.path)::text, NULL, NULL
       FROM seen AS s ORDER BY s.id DESC LIMIT 20)
    UNION ALL
    (SELECT 'source', count(*) OVER (), NULL, NULL, NULL, NULL, f.source, w.names
       FROM full_up AS f
       LEFT JOIN LATERAL (SELECT string_agg(p.name, '、' ORDER BY p.name) AS names FROM people AS p
                           WHERE CASE f.block_type WHEN 'account' THEN p.employee_no = f.source WHEN 'target' THEN lower(p.email) = f.source WHEN 'email_domain' THEN split_part(lower(p.email), '@', 2) = f.source
                                                    WHEN 'sender' THEN false WHEN 'sender_domain' THEN false
                                                       ELSE p.employee_no IN (SELECT u.employee_no FROM used AS u WHERE u.source = f.source) END) AS w ON true
      ORDER BY (w.names IS NULL), f.source LIMIT 20);
END;
$$;

COMMENT ON FUNCTION detection_rule.preview(integer, text, text, integer, integer, boolean, text) IS '一條還沒存的規則存了之後會怎樣，拿過去 24 小時的紀錄算：event＝符合條件的紀錄（最新 20 筆，total 是共幾筆）：時間、IP、帳號、站台功能；source＝預計封鎖對象（最多 20 個，total 是共幾個）：value_text 是哪一個，people_text 是登入過的哪幾個人會被擋到，沒有是空的；收到的信列的是寄件人。rule 是正在改的那一條，它原本怎麼數（幾個不同的、分開數、網段多大）照舊；條件寫錯時說出哪裡錯。';

GRANT EXECUTE ON FUNCTION detection_rule.preview(integer, text, text, integer, integer, boolean, text) TO kunigo;

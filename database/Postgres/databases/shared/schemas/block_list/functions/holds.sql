-- 擋著的是哪幾筆：一件事碰到黑名單上哪幾筆，請求和登入都問它
CREATE OR REPLACE FUNCTION block_list.holds(facts jsonb) RETURNS TABLE(block_id integer, reason text, new_device_only boolean, expires_at timestamp with time zone)
    LANGUAGE sql STABLE
    AS $$
    WITH visit AS (
        SELECT (facts ->> 'ip_address')::inet AS ip, facts ->> 'type' = 'request' AS is_request, facts ->> 'type' = 'mail_in' AS is_letter
    ), held AS (
        SELECT f.key AS type, left(f.value #>> '{}', 500) AS value FROM visit AS v CROSS JOIN LATERAL jsonb_each(facts) AS f WHERE v.is_request AND jsonb_typeof(f.value) IN ('string', 'number', 'boolean')
        UNION ALL
        SELECT 'ip', host(v.ip) FROM visit AS v WHERE v.is_request AND NOT ip_range.is_ours(v.ip)
        UNION ALL
        SELECT 'network', (network(set_masklen(v.ip, n)))::text FROM visit AS v CROSS JOIN LATERAL generate_series(0, masklen(host(v.ip)::inet)) AS n WHERE v.is_request AND NOT ip_range.is_ours(v.ip)
        UNION ALL
        SELECT w.type, w.value FROM visit AS v CROSS JOIN LATERAL (VALUES ('account', facts ->> 'employee_no'), ('target', lower(facts ->> 'target')), ('email_domain', split_part(lower(facts ->> 'target'), '@', 2))) AS w(type, value) WHERE NOT v.is_request AND NOT v.is_letter
        UNION ALL
        SELECT w.type, w.value FROM visit AS v CROSS JOIN LATERAL (SELECT lower(facts ->> 'sender') AS whole, split_part(lower(facts ->> 'sender'), '@', 2) AS domain) AS s
         CROSS JOIN LATERAL (VALUES ('sender', s.whole), ('target', s.whole), ('sender_domain', s.domain), ('email_domain', s.domain)) AS w(type, value) WHERE v.is_letter
    )
    SELECT l.id, l.reason, l.new_device_only, l.expires_at
      FROM visit AS v
     CROSS JOIN held AS h
     CROSS JOIN LATERAL (SELECT b.id, b.reason, b.new_device_only, b.expires_at FROM block_list.block_list AS b WHERE (b.type)::text = h.type AND b.value = h.value ORDER BY b.id DESC LIMIT 1) AS l
     WHERE (l.expires_at IS NULL OR l.expires_at > now()) AND NOT (v.is_letter AND l.new_device_only);
$$;

COMMENT ON FUNCTION block_list.holds(jsonb) IS '黑名單上現在擋著這件事的每一筆：facts 是事件紀錄的欄名對到值。請求比 IP、包含它的網段，和請求同名的每一欄；收到的信（mail_in）比寄件人的信箱和網域，只擋沒登入過的裝置的不算；其他的事（登入）比帳號（employee_no）、信箱（target）和信箱的網域；自己人的位址不比。';

GRANT EXECUTE ON FUNCTION block_list.holds(jsonb) TO kunigo;

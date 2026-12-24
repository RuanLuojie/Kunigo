-- 規則的字：一條規則怎麼數、做什麼，清單、紀錄、Cloudflare 那一邊寫同一種
CREATE OR REPLACE FUNCTION detection_rule.texts(rule jsonb, names jsonb) RETURNS TABLE(group_text text, count_text text, hold_text text, letter_text text, does_text text)
    LANGUAGE sql STABLE ROWS 1
    AS $$
    SELECT g.name, n.text, h.text, l.name,
           concat_ws('、',
               CASE WHEN r.blocks THEN h.text || CASE WHEN r.new_device_only THEN '，只限沒登入過的裝置' ELSE '' END
                                    || CASE WHEN r.own_count > 1 THEN '，只限其中自己滿 ' || r.own_count || u.name || '的 IP' ELSE '' END
                                    || CASE WHEN r.spares_used THEN '，最近 7 天有人登入著使用的 IP 不封鎖' ELSE '' END END,
               CASE WHEN r.notice_code IS NOT NULL THEN '寄送「' || COALESCE(l.name, r.notice_code) || '」給本人' END)
      FROM jsonb_to_record(rule) AS r(window_seconds integer, max_count integer, group_by text, split_by text, count_by text, ipv4_prefix integer, ipv6_prefix integer, blocks boolean, own_count integer, spares_used boolean, new_device_only boolean, hold_seconds integer, notice_code text)
     CROSS JOIN LATERAL (SELECT CASE (r.count_by)::text WHEN 'target' THEN ' 個不同的信箱' WHEN 'path' THEN ' 個不同的網址' ELSE CASE WHEN r.count_by IS NULL THEN ' 次' ELSE ' 個不同的 ' || r.count_by END END AS name) AS u
     CROSS JOIN LATERAL (SELECT CASE WHEN r.hold_seconds IS NULL THEN '永久封鎖' ELSE '封鎖 ' || (SELECT s.text FROM detection_rule.span(r.hold_seconds) AS s) END AS text) AS h
     CROSS JOIN LATERAL (SELECT (names ->> ('group ' || r.group_by)) || CASE WHEN (r.group_by)::text = 'network' THEN '（' || concat_ws('、', 'IPv4 /' || r.ipv4_prefix, 'IPv6 /' || r.ipv6_prefix) || '）' ELSE '' END AS name) AS g
     CROSS JOIN LATERAL (SELECT CASE WHEN r.max_count = 1 AND r.count_by IS NULL THEN '符合 1 次'
                                     ELSE (SELECT s.text FROM detection_rule.span(r.window_seconds) AS s) || '內同一個' || CASE WHEN g.name ~ '^[A-Z]' THEN ' ' ELSE '' END
                                          || CASE WHEN (r.group_by)::text = 'asn' THEN '網路合起來' ELSE g.name END || CASE WHEN (r.split_by)::text = 'employee_no' THEN '（登入的人各算各的）' ELSE '' END
                                          || CASE WHEN (r.group_by)::text = 'ip' AND r.split_by IS NULL THEN ' ' ELSE '' END || '滿 ' || r.max_count || u.name END AS text) AS n
     CROSS JOIN LATERAL (SELECT names ->> ('letter ' || r.notice_code) AS name) AS l;
$$;

COMMENT ON FUNCTION detection_rule.texts(jsonb, jsonb) IS '一條規則（rule 是 detection_rule 的欄名對到值，names 是 detection_rule.names()）在畫面上的字：group_text 封鎖對象、count_text 觸發次數、hold_text 封鎖時間、letter_text 通知信範本、does_text 處理方式。';

GRANT EXECUTE ON FUNCTION detection_rule.texts(jsonb, jsonb) TO kunigo;

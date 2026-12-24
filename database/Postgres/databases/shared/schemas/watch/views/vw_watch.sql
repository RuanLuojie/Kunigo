-- 監控台：照時間範圍算出每一種功能的每一件事、注意事項和長條圖
CREATE VIEW watch.vw_watch WITH (security_invoker = true) AS
WITH span(range, range_text, position, slots, step, step_text) AS (
    VALUES ('1h', '近 1 小時', 1, 12, interval '5 minutes', '5 分鐘'),
           ('24h', '近 24 小時', 2, 24, interval '1 hour', '1 小時'),
           ('7d', '近 7 天', 3, 7, interval '1 day', '1 天'),
           ('30d', '近 30 天', 4, 30, interval '1 day', '1 天')
), part(part, part_name, position, settings) AS (
    VALUES ('mail', '寄信', 1, 'mail'), ('security', '資安', 2, 'rules')
), used AS MATERIALIZED (
    SELECT 'mail' AS part, CASE WHEN bool_or(s.state = 'on') THEN 'on' WHEN bool_or(s.state = 'off') THEN 'off' ELSE 'none' END AS state
      FROM sender.vw_sender AS s
    UNION ALL
    SELECT 'security', CASE WHEN count(*) > 0 THEN 'on' ELSE 'off' END
      FROM detection_rule.vw_detection_rule AS r WHERE r.blocks
), place AS MATERIALIZED (
    SELECT p.part, o.position, p.settings, (g.code)::text AS code,
           CASE WHEN g.asset_type = 'component' THEN 'set' ELSE 'page' END AS mark,
           CASE WHEN g.asset_type = 'component' THEN p.part_name || '的設定' ELSE (g.title)::text END AS title,
           (g.controller)::text AS controller,
           CASE WHEN g.asset_type = 'component' THEN 'Index' ELSE (g.action)::text END AS action
      FROM (VALUES ('security', 1, 'manage-ban'), ('security', 2, 'manage-org-people'), ('security', 3, 'manage-watch.settings'),
                   ('mail', 1, 'manage-mail-letters'), ('mail', 2, 'manage-org-people'), ('mail', 3, 'manage-watch.settings')) AS o(part, position, code)
      JOIN part AS p ON p.part = o.part
      JOIN asset_registry.vw_asset_registry AS g ON (g.type)::text = 'asset' AND g.granted AND (g.code)::text = o.code
), act AS MATERIALIZED (
    SELECT (g.code)::text AS code, (g.controller)::text AS controller, (g.part)::text AS part, (g.title)::text AS title
      FROM asset_registry.vw_asset_registry AS g
     WHERE (g.type)::text = 'asset' AND g.granted AND (g.code)::text IN ('manage-ban.lift', 'manage-mail-letters.retry')
), tile(part, key, position, name, unit, up, mean) AS (
    VALUES ('security', 'blocked', 1, '已封鎖請求', '個', 'bad', false),
           ('security', 'sources', 2, '新增封鎖對象', '個', 'bad', false),
           ('security', 'failed', 3, '登入失敗', '次', 'bad', false),
           ('security', 'letters', 4, '寄出的安全信', '封', 'plain', false),
           ('mail', 'sent', 1, '已寄出', '封', 'plain', false),
           ('mail', 'stuck', 2, '寄送失敗', '封', 'bad', false),
           ('mail', 'turned', 3, '寄件服務切換', '次', 'bad', false),
           ('mail', 'wait', 4, '平均等待', '秒', 'bad', true)
), letter AS (
    SELECT m.type, m.key, m.created_at AS at, m.amount, m.who_text AS who, m.key || '-' || m.mail_id AS id, m.part, m.level, m.what, m.result, m.go_code,
           m.trend_name, m.trend_unit, m.key AS trend_key, m.trend_who, m.facts, m.recent, m.mail_id, m.state
      FROM mail.vw_mail AS m
     WHERE m.type IN ('mark', 'event')
), stopped AS MATERIALIZED (
    SELECT b.id, b.type, b.type_text, b.value, b.value_text, b.state, b.reason, b.rule_id, b.blocked_by, b.blocked_at, b.expires_at, b.expires_text, b.lifted_at, b.created_text, b.updated_at
      FROM block_list.vw_block_list AS b
     WHERE b.id IS NOT NULL
), event AS (
    SELECT 'block-' || b.id AS id, 'security' AS part, b.updated_at AS at,
           CASE b.state WHEN 'blocked' THEN 'serious' ELSE 'notice' END AS level,
           b.value_text AS who,
           CASE WHEN b.rule_id IS NULL THEN '手動加進黑名單' ELSE b.reason END AS what,
           CASE WHEN b.state = 'blocked' AND b.expires_at IS NULL THEN '永久封鎖'
                WHEN b.state = 'blocked' THEN '擋到 ' || b.expires_text
                WHEN b.lifted_at IS NOT NULL THEN '已解除，現在沒有擋'
                ELSE '已到期，現在沒有擋' END AS result,
           CASE b.state WHEN 'blocked' THEN 'manage-ban' END AS go_code,
           '來源請求數' AS trend_name, '個' AS trend_unit, 'requests' AS trend_key, NULL::text AS trend_who,
           b.type AS source_type, b.value AS source,
           jsonb_build_array(
               jsonb_build_array('封鎖種類', b.type_text),
               jsonb_build_array('封鎖者', CASE WHEN b.rule_id IS NULL THEN COALESCE((SELECT (p.name)::text FROM principal.vw_principal AS p WHERE p.type = 'user' AND p.employee_no = b.blocked_by LIMIT 1), b.blocked_by, '手動') ELSE '偵測規則' END),
               jsonb_build_array('封鎖開始時間', b.created_text)) AS facts,
           NULL::jsonb AS recent,
           CASE b.state WHEN 'blocked' THEN 'manage-ban.lift' END AS act_code, (b.id)::text AS act_id, false AS act_sure
      FROM stopped AS b
     WHERE b.updated_at > now() - interval '30 days'
    UNION ALL
    SELECT l.id, l.part, l.at, l.level, l.who, l.what, l.result, l.go_code, l.trend_name, l.trend_unit, l.trend_key, l.trend_who, NULL, NULL, l.facts, l.recent,
           CASE l.trend_key WHEN 'stuck' THEN 'manage-mail-letters.retry' END, (l.mail_id)::text, l.state = 'uncertain'
      FROM letter AS l
     WHERE l.type = 'event' AND l.at > now() - interval '30 days'
    UNION ALL
    SELECT 'address', 'security', now(), 'notice', (b.site)::text, '網域沒有接對', f.reason || '：' || f.remedy,
           NULL, '檢查網域', '次', 'address', NULL, NULL, NULL,
           jsonb_build_array(
               jsonb_build_array('上次檢查', to_char(f.asked_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI')),
               jsonb_build_array('下次檢查', '管理員登入的時候')),
           (SELECT jsonb_agg(jsonb_build_array(to_char(a.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), COALESCE('帶來的網域是 ' || r.host || '，訪客的 IP 是 ' || host(r.ip_address), '沒有走到站台')) ORDER BY a.id DESC)
              FROM (SELECT e.id, e.notice_token, e.created_at FROM event_log.vw_event_log AS e WHERE (e.type)::text = 'address_ask' AND (e.target)::text = (b.site)::text ORDER BY e.id DESC LIMIT 5) AS a
              LEFT JOIN event_log.vw_event_log AS r ON (r.type)::text = 'address' AND r.notice_token = a.notice_token), NULL, NULL, NULL
      FROM brand.vw_brand AS b
     CROSS JOIN LATERAL brand.address_fault(b.site) AS f
     WHERE f.asked_at < now() - interval '30 seconds'
), listed AS (
    SELECT s.range, s.range_text, s.slots, s.step, s.step_text, e.*,
           (row_number() OVER w)::integer AS position,
           (count(*) OVER (PARTITION BY s.range, e.part))::integer AS total
      FROM span AS s
      JOIN event AS e ON e.at > now() - s.step * s.slots
    WINDOW w AS (PARTITION BY s.range, e.part ORDER BY CASE e.level WHEN 'serious' THEN 0 ELSE 1 END, e.at DESC, e.id)
)
SELECT ('range')::character varying(10) AS type,
       (s.range)::character varying(10) AS range,
       (s.range_text)::character varying(20) AS range_text,
       (s.position)::integer AS "position",
       (NULL)::character varying(20) AS part,
       (NULL)::character varying(60) AS id,
       (NULL)::text AS name,
       (NULL)::character varying(10) AS level,
       (NULL)::text AS state_text,
       (NULL)::character varying(10) AS unit,
       (NULL)::character varying(20) AS now_text,
       (NULL)::character varying(40) AS delta_text,
       (NULL)::character varying(10) AS tone,
       (NULL)::text AS alert,
       (NULL)::text AS what,
       (NULL)::text AS result,
       (NULL)::character varying(20) AS at_text,
       (NULL)::integer AS total,
       (NULL)::character varying(50) AS go_code,
       (NULL)::character varying(10) AS step_text,
       (NULL)::text AS trend_name,
       (NULL)::text[] AS lines,
       (NULL)::text[] AS bars,
       (NULL)::numeric[] AS heights,
       (NULL)::text[] AS whens,
       (NULL)::text[] AS axis,
       (NULL)::text[] AS fact_names,
       (NULL)::text[] AS fact_values,
       (NULL)::text[] AS recent_times,
       (NULL)::text[] AS recent_texts,
       (s.range = '24h')::boolean AS is_default,
       (NULL)::character varying(10) AS settings,
       (NULL)::character varying(10) AS go_mark,
       (NULL)::text AS go_title,
       (NULL)::character varying(100) AS go_controller,
       (NULL)::character varying(100) AS go_action,
       (NULL)::character varying(100) AS act_controller,
       (NULL)::character varying(100) AS act_action,
       (NULL)::text AS act_title,
       (NULL)::character varying(60) AS act_id,
       (NULL)::character varying(100) AS act_undo,
       (NULL)::boolean AS act_sure
  FROM span AS s
UNION ALL
SELECT ('part')::character varying(10) AS type,
       (s.range)::character varying(10) AS range,
       (s.range_text)::character varying(20) AS range_text,
       (p.position)::integer AS "position",
       (p.part)::character varying(20) AS part,
       (p.part)::character varying(60) AS id,
       (p.part_name)::text AS name,
       (CASE WHEN u.state <> 'on' THEN 'off' WHEN c.serious > 0 THEN 'serious' WHEN c.notice > 0 THEN 'notice' ELSE 'fine' END)::character varying(10) AS level,
       (CASE u.state WHEN 'off' THEN '停用' WHEN 'none' THEN '未連接'
             ELSE COALESCE(NULLIF(concat_ws('、', CASE WHEN c.serious > 0 THEN c.serious || ' 件嚴重' END, CASE WHEN c.notice > 0 THEN c.notice || ' 件注意' END), ''), '沒有注意事項') END)::text AS state_text,
       (NULL)::character varying(10) AS unit,
       (NULL)::character varying(20) AS now_text,
       (NULL)::character varying(40) AS delta_text,
       (NULL)::character varying(10) AS tone,
       (NULL)::text AS alert,
       (NULL)::text AS what,
       (NULL)::text AS result,
       (to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'HH24:MI:SS'))::character varying(20) AS at_text,
       (c.serious + c.notice)::integer AS total,
       (NULL)::character varying(50) AS go_code,
       (NULL)::character varying(10) AS step_text,
       (NULL)::text AS trend_name,
       (NULL)::text[] AS lines,
       (NULL)::text[] AS bars,
       (NULL)::numeric[] AS heights,
       (NULL)::text[] AS whens,
       (NULL)::text[] AS axis,
       (NULL)::text[] AS fact_names,
       (NULL)::text[] AS fact_values,
       (NULL)::text[] AS recent_times,
       (NULL)::text[] AS recent_texts,
       (p.position = 1)::boolean AS is_default,
       (p.settings)::character varying(10) AS settings,
       (NULL)::character varying(10) AS go_mark,
       (NULL)::text AS go_title,
       (NULL)::character varying(100) AS go_controller,
       (NULL)::character varying(100) AS go_action,
       (NULL)::character varying(100) AS act_controller,
       (NULL)::character varying(100) AS act_action,
       (NULL)::text AS act_title,
       (NULL)::character varying(60) AS act_id,
       (NULL)::character varying(100) AS act_undo,
       (NULL)::boolean AS act_sure
  FROM span AS s
 CROSS JOIN part AS p
  JOIN used AS u ON u.part = p.part
 CROSS JOIN LATERAL (SELECT count(*) FILTER (WHERE l.level = 'serious') AS serious, count(*) FILTER (WHERE l.level = 'notice') AS notice
                       FROM listed AS l WHERE l.range = s.range AND l.part = p.part) AS c
UNION ALL
SELECT ('tile')::character varying(10) AS type,
       (s.range)::character varying(10) AS range,
       (s.range_text)::character varying(20) AS range_text,
       (t.position)::integer AS "position",
       (t.part)::character varying(20) AS part,
       (t.key)::character varying(60) AS id,
       (t.name)::text AS name,
       (NULL)::character varying(10) AS level,
       (NULL)::text AS state_text,
       (t.unit)::character varying(10) AS unit,
       (COALESCE(to_char(g.now, 'FM999,999,990'), '—'))::character varying(20) AS now_text,
       (CASE WHEN g.now IS NULL THEN '這一段沒有信'
            WHEN g.before IS NULL THEN '前一段沒有信'
            WHEN g.now = g.before THEN '跟前一段一樣'
            WHEN g.before = 0 THEN '前一段是 0'
            ELSE CASE WHEN g.now > g.before THEN '▲ 多 ' ELSE '▼ 少 ' END || GREATEST(1, round(abs(g.now - g.before) / g.before * 100)) || '%，跟前一段比' END)::character varying(40) AS delta_text,
       (CASE WHEN t.up = 'plain' OR g.now IS NULL OR COALESCE(g.before, 0) = 0 OR g.now = g.before THEN 'plain' WHEN g.now > g.before THEN 'bad' ELSE 'good' END)::character varying(10) AS tone,
       (CASE WHEN t.key = 'blocked' AND g.before > 0 AND g.now > g.before * 1.2 THEN '比前一段多兩成以上'
            WHEN t.key = 'failed' AND g.before > 0 AND g.now >= g.before * 2 THEN '是前一段的兩倍以上'
            WHEN t.key = 'failed' AND g.before = 0 AND g.now >= 10 THEN '前一段沒有，這一段有 ' || to_char(g.now, 'FM999,999,990') || ' 次'
            WHEN t.key = 'stuck' AND g.now > 0 THEN '有信寄不出去'
            WHEN t.key = 'wait' AND g.now > 60 THEN '超過 1 分鐘' END)::text AS alert,
       (NULL)::text AS what,
       (NULL)::text AS result,
       (NULL)::character varying(20) AS at_text,
       (NULL)::integer AS total,
       (NULL)::character varying(50) AS go_code,
       (s.step_text)::character varying(10) AS step_text,
       (NULL)::text AS trend_name,
       (g.lines)::text[] AS lines,
       (g.bars)::text[] AS bars,
       (g.heights)::numeric[] AS heights,
       (g.whens)::text[] AS whens,
       (g.axis)::text[] AS axis,
       (NULL)::text[] AS fact_names,
       (NULL)::text[] AS fact_values,
       (NULL)::text[] AS recent_times,
       (NULL)::text[] AS recent_texts,
       (NULL)::boolean AS is_default,
       (NULL)::character varying(10) AS settings,
       (NULL)::character varying(10) AS go_mark,
       (NULL)::text AS go_title,
       (NULL)::character varying(100) AS go_controller,
       (NULL)::character varying(100) AS go_action,
       (NULL)::character varying(100) AS act_controller,
       (NULL)::character varying(100) AS act_action,
       (NULL)::text AS act_title,
       (NULL)::character varying(60) AS act_id,
       (NULL)::character varying(100) AS act_undo,
       (NULL)::boolean AS act_sure
  FROM span AS s
 CROSS JOIN tile AS t
 CROSS JOIN LATERAL (
        SELECT h.*
          FROM (SELECT array_agg(m.at) AS at, array_agg(m.amount) AS amount FROM (
                SELECT e.at, (e.amount)::numeric FROM event_log.times_of(t.key, now() - s.step * s.slots * 2) AS e
                UNION ALL
                SELECT b.blocked_at, 1 FROM stopped AS b WHERE t.key = 'sources' AND b.blocked_at > now() - s.step * s.slots * 2
                UNION ALL
                SELECT l.at, l.amount FROM letter AS l WHERE l.type = 'mark' AND l.key = t.key AND l.at > now() - s.step * s.slots * 2
               ) AS m) AS d
         CROSS JOIN LATERAL watch.chart(d.at, d.amount, s.slots, s.step, t.mean) AS h) AS g
UNION ALL
SELECT ('event')::character varying(10) AS type,
       (l.range)::character varying(10) AS range,
       (l.range_text)::character varying(20) AS range_text,
       (l.position)::integer AS "position",
       (l.part)::character varying(20) AS part,
       (l.id)::character varying(60) AS id,
       (l.who)::text AS name,
       (l.level)::character varying(10) AS level,
       (CASE l.level WHEN 'serious' THEN '嚴重' ELSE '注意' END)::text AS state_text,
       (NULL)::character varying(10) AS unit,
       (NULL)::character varying(20) AS now_text,
       (NULL)::character varying(40) AS delta_text,
       (NULL)::character varying(10) AS tone,
       (NULL)::text AS alert,
       (l.what)::text AS what,
       (l.result)::text AS result,
       (to_char(l.at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(20) AS at_text,
       (l.total)::integer AS total,
       (l.go_code)::character varying(50) AS go_code,
       (NULL)::character varying(10) AS step_text,
       (NULL)::text AS trend_name,
       (NULL)::text[] AS lines,
       (NULL)::text[] AS bars,
       (NULL)::numeric[] AS heights,
       (NULL)::text[] AS whens,
       (NULL)::text[] AS axis,
       (NULL)::text[] AS fact_names,
       (NULL)::text[] AS fact_values,
       (NULL)::text[] AS recent_times,
       (NULL)::text[] AS recent_texts,
       (NULL)::boolean AS is_default,
       (NULL)::character varying(10) AS settings,
       (NULL)::character varying(10) AS go_mark,
       (NULL)::text AS go_title,
       (NULL)::character varying(100) AS go_controller,
       (NULL)::character varying(100) AS go_action,
       (NULL)::character varying(100) AS act_controller,
       (NULL)::character varying(100) AS act_action,
       (NULL)::text AS act_title,
       (NULL)::character varying(60) AS act_id,
       (NULL)::character varying(100) AS act_undo,
       (NULL)::boolean AS act_sure
  FROM listed AS l
UNION ALL
SELECT ('detail')::character varying(10) AS type,
       (l.range)::character varying(10) AS range,
       (l.range_text)::character varying(20) AS range_text,
       (l.position)::integer AS "position",
       (l.part)::character varying(20) AS part,
       (l.id)::character varying(60) AS id,
       (l.who)::text AS name,
       (l.level)::character varying(10) AS level,
       (CASE l.level WHEN 'serious' THEN '嚴重' ELSE '注意' END)::text AS state_text,
       (l.trend_unit)::character varying(10) AS unit,
       (NULL)::character varying(20) AS now_text,
       (NULL)::character varying(40) AS delta_text,
       (NULL)::character varying(10) AS tone,
       (NULL)::text AS alert,
       (l.what)::text AS what,
       (l.result)::text AS result,
       (to_char(l.at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(20) AS at_text,
       (l.total)::integer AS total,
       (l.go_code)::character varying(50) AS go_code,
       (l.step_text)::character varying(10) AS step_text,
       (l.trend_name)::text AS trend_name,
       (g.lines)::text[] AS lines,
       (g.bars)::text[] AS bars,
       (g.heights)::numeric[] AS heights,
       (g.whens)::text[] AS whens,
       (g.axis)::text[] AS axis,
       (ARRAY(SELECT x.item ->> 0 FROM jsonb_array_elements(l.facts || COALESCE(k.place, '[]'::jsonb)) WITH ORDINALITY AS x(item, seat) ORDER BY x.seat))::text[] AS fact_names,
       (ARRAY(SELECT x.item ->> 1 FROM jsonb_array_elements(l.facts || COALESCE(k.place, '[]'::jsonb)) WITH ORDINALITY AS x(item, seat) ORDER BY x.seat))::text[] AS fact_values,
       (ARRAY(SELECT x.item ->> 0 FROM jsonb_array_elements(COALESCE(l.recent, k.recent, '[]'::jsonb)) WITH ORDINALITY AS x(item, seat) ORDER BY x.seat))::text[] AS recent_times,
       (ARRAY(SELECT x.item ->> 1 FROM jsonb_array_elements(COALESCE(l.recent, k.recent, '[]'::jsonb)) WITH ORDINALITY AS x(item, seat) ORDER BY x.seat))::text[] AS recent_texts,
       (NULL)::boolean AS is_default,
       (h.settings)::character varying(10) AS settings,
       (h.mark)::character varying(10) AS go_mark,
       (h.title)::text AS go_title,
       (h.controller)::character varying(100) AS go_controller,
       (h.action)::character varying(100) AS go_action,
       (a.controller)::character varying(100) AS act_controller,
       (a.part)::character varying(100) AS act_action,
       (a.title)::text AS act_title,
       (CASE WHEN a.code IS NOT NULL THEN l.act_id END)::character varying(60) AS act_id,
       (CASE a.part WHEN 'lift' THEN 'restore' END)::character varying(100) AS act_undo,
       (l.act_sure)::boolean AS act_sure
  FROM listed AS l
  LEFT JOIN place AS h ON h.part = l.part AND h.code = l.go_code
  LEFT JOIN act AS a ON a.code = l.act_code
  LEFT JOIN LATERAL (
        SELECT array_agg(e.created_at) FILTER (WHERE e.type = 'request' AND e.created_at > now() - l.step * l.slots) AS at,
               (SELECT jsonb_agg(jsonb_build_array(to_char(r.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), r.text) ORDER BY r.created_at DESC)
                  FROM unnest((array_agg(e.created_at ORDER BY e.created_at DESC))[1:5],
                              (array_agg(CASE e.type WHEN 'request' THEN concat_ws('，', '打了 ' || left(e.path, 120), '回 ' || e.status_code) WHEN 'login_failed' THEN '登入失敗' WHEN 'login_blocked' THEN '在黑名單上，沒有放行' WHEN 'login' THEN '登入' WHEN 'logout_all' THEN '登出所有裝置'
                                             WHEN 'device_request' THEN '新裝置等核准' WHEN 'join_request' THEN '第一台裝置等設定連結' WHEN 'device_add' THEN '核准一台新裝置' WHEN 'device_join' THEN '用設定連結加入裝置' WHEN 'device_refused' THEN '拒絕一台新裝置' WHEN 'vault_open' THEN '打開保險箱' WHEN 'vault_new' THEN '建立保險箱' WHEN 'mail_in' THEN '收到一封信' WHEN 'mail_out' THEN '寄出一封信'
                                             WHEN 'address' THEN '檢查網域有沒有接對' WHEN 'error' THEN '站台出錯' WHEN 'change' THEN '改了一筆資料' ELSE '其他紀錄（' || e.type || '）' END ORDER BY e.created_at DESC))[1:5]) AS r(created_at, text)) AS recent,
               jsonb_build_array(
                   jsonb_build_array('國家', COALESCE((array_agg(e.country ORDER BY e.created_at DESC) FILTER (WHERE e.country IS NOT NULL))[1], '—')),
                   jsonb_build_array('網路', COALESCE('AS' || (array_agg(e.asn ORDER BY e.created_at DESC) FILTER (WHERE e.asn IS NOT NULL))[1], '—'))) AS place
          FROM event_log.events_of(l.source_type, l.source) AS e
         WHERE l.source IS NOT NULL
        HAVING l.source IS NOT NULL) AS k ON true
 CROSS JOIN LATERAL (
        SELECT h.*
          FROM (SELECT array_agg(m.at) AS at, array_agg(m.amount) AS amount FROM (SELECT u.at, 1::numeric AS amount FROM unnest(k.at) AS u(at)
                UNION ALL
                SELECT w.at, w.amount FROM letter AS w WHERE w.type = 'mark' AND w.key = l.trend_key AND (l.trend_who IS NULL OR w.who = l.trend_who) AND w.at > now() - l.step * l.slots
                UNION ALL
                SELECT a.created_at, 1 FROM event_log.vw_event_log AS a WHERE l.trend_key = 'address' AND (a.type)::text = 'address_ask' AND (a.target)::text = l.who AND a.created_at > now() - l.step * l.slots) AS m) AS d
         CROSS JOIN LATERAL watch.chart(d.at, d.amount, l.slots, l.step, false) AS h) AS g
UNION ALL
SELECT ('place')::character varying(10) AS type,
       (NULL)::character varying(10) AS range,
       (NULL)::character varying(20) AS range_text,
       (h.position)::integer AS "position",
       (h.part)::character varying(20) AS part,
       (NULL)::character varying(60) AS id,
       (NULL)::text AS name,
       (NULL)::character varying(10) AS level,
       (NULL)::text AS state_text,
       (NULL)::character varying(10) AS unit,
       (NULL)::character varying(20) AS now_text,
       (NULL)::character varying(40) AS delta_text,
       (NULL)::character varying(10) AS tone,
       (NULL)::text AS alert,
       (NULL)::text AS what,
       (NULL)::text AS result,
       (NULL)::character varying(20) AS at_text,
       (NULL)::integer AS total,
       (h.code)::character varying(50) AS go_code,
       (NULL)::character varying(10) AS step_text,
       (NULL)::text AS trend_name,
       (NULL)::text[] AS lines,
       (NULL)::text[] AS bars,
       (NULL)::numeric[] AS heights,
       (NULL)::text[] AS whens,
       (NULL)::text[] AS axis,
       (NULL)::text[] AS fact_names,
       (NULL)::text[] AS fact_values,
       (NULL)::text[] AS recent_times,
       (NULL)::text[] AS recent_texts,
       (NULL)::boolean AS is_default,
       (h.settings)::character varying(10) AS settings,
       (h.mark)::character varying(10) AS go_mark,
       (h.title)::text AS go_title,
       (h.controller)::character varying(100) AS go_controller,
       (h.action)::character varying(100) AS go_action,
       (NULL)::character varying(100) AS act_controller,
       (NULL)::character varying(100) AS act_action,
       (NULL)::text AS act_title,
       (NULL)::character varying(60) AS act_id,
       (NULL)::character varying(100) AS act_undo,
       (NULL)::boolean AS act_sure
  FROM place AS h
 WHERE h.position IS NOT NULL;

COMMENT ON VIEW watch.vw_watch IS '監控台畫面上的每一樣東西，照「時間範圍」各算一份；數字都從發生過的事算。';
COMMENT ON COLUMN watch.vw_watch.type IS 'range＝一種「時間範圍」；part＝一種功能現在怎樣；tile＝一件事的數字和長條圖；event＝一筆注意事項；detail＝那一筆的現況、走勢、最近的事件；place＝能處理一種功能、登入的人也進得去的一頁。';
COMMENT ON COLUMN watch.vw_watch.is_default IS '[range] 沒說時間範圍時看的那一段（近 24 小時）；[part] 沒說看哪一種功能時看的那一種（排第一的）；其他種類是空的。';
COMMENT ON COLUMN watch.vw_watch.range IS '時間範圍：1h、24h、7d、30d；[place] 是空的。';
COMMENT ON COLUMN watch.vw_watch.range_text IS '時間範圍在畫面上的字，例：近 24 小時。';
COMMENT ON COLUMN watch.vw_watch.position IS '在畫面上排第幾個，從 1 開始；[event][detail] 嚴重的在前面，一樣嚴重的新的在前面。';
COMMENT ON COLUMN watch.vw_watch.part IS '哪一種功能：mail＝寄信；security＝資安。';
COMMENT ON COLUMN watch.vw_watch.id IS '[part][tile] 代號；[event][detail] 那一筆的編號。';
COMMENT ON COLUMN watch.vw_watch.name IS '[part][tile] 名稱；[event][detail] 是誰、哪一個來源、哪一封信。';
COMMENT ON COLUMN watch.vw_watch.level IS '[part][event][detail] serious＝嚴重；notice＝注意；fine＝沒有注意事項；[part] off＝停用、未連接。';
COMMENT ON COLUMN watch.vw_watch.state_text IS '[part] 幾件嚴重、幾件注意，用不到的是停用、未連接；[event][detail] 嚴重、注意。';
COMMENT ON COLUMN watch.vw_watch.unit IS '[tile][detail] 長條圖的單位。';
COMMENT ON COLUMN watch.vw_watch.now_text IS '[tile] 這一段多少。';
COMMENT ON COLUMN watch.vw_watch.delta_text IS '[tile] 跟前一段一樣長的時間比。';
COMMENT ON COLUMN watch.vw_watch.tone IS '[tile] 變化是 bad＝變壞；good＝變好；plain＝看不出好壞。';
COMMENT ON COLUMN watch.vw_watch.alert IS '[tile] 注意原因，不用注意是空的。';
COMMENT ON COLUMN watch.vw_watch.what IS '[event][detail] 發生什麼事。';
COMMENT ON COLUMN watch.vw_watch.result IS '[event][detail] 處理結果。';
COMMENT ON COLUMN watch.vw_watch.at_text IS '[part] 現在的時間，時:分:秒；[event][detail] 什麼時候；都是公司設定的時區。';
COMMENT ON COLUMN watch.vw_watch.total IS '[part][event][detail] 這一種功能的注意事項共幾筆。';
COMMENT ON COLUMN watch.vw_watch.go_code IS '[event][detail][place] 能處理的那一頁在目錄上的代碼；在監控台的設定處理的是「設定」那顆按鈕的代碼；沒有是空的。';
COMMENT ON COLUMN watch.vw_watch.step_text IS '[tile][detail] 一根長條是多久。';
COMMENT ON COLUMN watch.vw_watch.trend_name IS '[detail] 它的走勢圖叫什麼。';
COMMENT ON COLUMN watch.vw_watch.lines IS '[tile][detail] 長條圖三條橫線左邊的字，由上往下。';
COMMENT ON COLUMN watch.vw_watch.bars IS '[tile][detail] 長條圖每一根的數字，舊的在前；heights、whens 同一個位置是同一根。';
COMMENT ON COLUMN watch.vw_watch.heights IS '[tile][detail] 長條圖每一根的高度，佔整張圖高的百分比。';
COMMENT ON COLUMN watch.vw_watch.whens IS '[tile][detail] 長條圖每一根從什麼時候到什麼時候。';
COMMENT ON COLUMN watch.vw_watch.axis IS '[tile][detail] 長條圖橫軸最左、中間、最右的字。';
COMMENT ON COLUMN watch.vw_watch.fact_names IS '[detail] 現況每一項的名稱；fact_values 同一個位置是它的值。';
COMMENT ON COLUMN watch.vw_watch.fact_values IS '[detail] 現況每一項的值。';
COMMENT ON COLUMN watch.vw_watch.recent_times IS '[detail] 最近的事件每一件的時間，新的在前面；recent_texts 同一個位置是做了什麼。';
COMMENT ON COLUMN watch.vw_watch.recent_texts IS '[detail] 最近的事件每一件做了什麼。';
COMMENT ON COLUMN watch.vw_watch.settings IS '[part][detail][place] 這一種功能在監控台設定裡的代號：mail＝寄件服務；rules＝防火牆。';
COMMENT ON COLUMN watch.vw_watch.go_mark IS '[detail][place] 去哪裡處理：page＝另一頁；set＝監控台的設定；登入的人進不去是空的。';
COMMENT ON COLUMN watch.vw_watch.go_title IS '[detail][place] 去處理的那一頁的名稱；登入的人進不去是空的。';
COMMENT ON COLUMN watch.vw_watch.go_controller IS '[detail][place] 去處理的那一頁的網址前半段。';
COMMENT ON COLUMN watch.vw_watch.go_action IS '[detail][place] 去處理的那一頁的網址後半段。';
COMMENT ON COLUMN watch.vw_watch.act_controller IS '[detail] 在這裡就能處理時，做那個動作的網址前半段；不能在這裡處理、登入的人不能按是空的。';
COMMENT ON COLUMN watch.vw_watch.act_action IS '[detail] 在這裡就能處理時，那個動作的網址後半段：lift＝解除；retry＝重寄。';
COMMENT ON COLUMN watch.vw_watch.act_title IS '[detail] 在這裡就能處理時，按鈕上的字。';
COMMENT ON COLUMN watch.vw_watch.act_id IS '[detail] 在這裡就能處理時，要處理的是哪一筆：黑名單的編號、信的編號。';
COMMENT ON COLUMN watch.vw_watch.act_undo IS '[detail] 做完能復原的，復原的網址後半段；不能復原是空的。';
COMMENT ON COLUMN watch.vw_watch.act_sure IS '[detail] 做之前要再按一次：重寄一封不知道對方收到了沒的信。';

GRANT SELECT ON watch.vw_watch TO kunigo;

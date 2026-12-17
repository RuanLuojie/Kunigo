-- 監控台畫面上的每一樣東西，照「看多久」（range）各算一份；資安從這一庫算，寄信和安全信從 mail 庫的 vw_mail_event 算
-- type：range 一種「看多久」；part 一種功能現在怎樣；tile 一件事的數字和長條圖；event 要注意的一筆；detail 那一筆的現況、走勢、最近的事件；place 處理的地方
CREATE VIEW event_log.vw_watch WITH (security_invoker = true) AS
WITH span(range, range_text, position, slots, step, step_text) AS (
    VALUES ('1h', '近 1 小時', 1, 12, interval '5 minutes', '5 分鐘'),
           ('24h', '近 24 小時', 2, 24, interval '1 hour', '1 小時'),
           ('7d', '近 7 天', 3, 7, interval '1 day', '1 天'),
           ('30d', '近 30 天', 4, 30, interval '1 day', '1 天')
), part(part, part_name, position) AS (
    VALUES ('mail', '寄信', 1), ('security', '資安', 2)
), tile(part, key, position, name, unit, up, mean) AS (
    -- up：變多是壞事（bad），還是看不出好壞（plain）
    VALUES ('security', 'blocked', 1, '被擋的請求', '個', 'bad', false),
           ('security', 'sources', 2, '新進黑名單的來源', '個', 'bad', false),
           ('security', 'failed', 3, '登入失敗', '次', 'bad', false),
           ('security', 'letters', 4, '寄出的安全信', '封', 'plain', false),
           ('mail', 'sent', 1, '已寄出', '封', 'plain', false),
           ('mail', 'stuck', 2, '寄不出去', '封', 'bad', false),
           ('mail', 'turned', 3, '改用下一個寄件服務', '次', 'bad', false),
           ('mail', 'wait', 4, '平均等待', '秒', 'bad', true)
), letter AS (
    SELECT * FROM mail.vw_mail_event
), event AS (
    -- 這段時間被擋的每一個來源：時間是最後一次被擋、延長、解除的時間；還擋著是嚴重，到黑名單處理；到期、解除了是注意
    SELECT 'block-' || b.id AS id, 'security' AS part, b.updated_at AS at,
           CASE b.state WHEN 'blocked' THEN 'serious' ELSE 'notice' END AS level,
           b.value_text AS who,
           CASE WHEN b.rule_id IS NULL THEN '手動加進黑名單' ELSE b.reason END AS what,
           CASE WHEN b.state = 'blocked' AND b.expires_at IS NULL THEN '一直擋'
                WHEN b.state = 'blocked' THEN '擋到 ' || b.expires_text
                WHEN b.lifted_at IS NOT NULL THEN '已解除，現在沒有擋'
                ELSE '已到期，現在沒有擋' END AS result,
           CASE b.state WHEN 'blocked' THEN 'manage-ban' END AS go_code,
           '這個來源的請求' AS trend_name, '個' AS trend_unit, 'requests' AS trend_key, NULL::text AS trend_who,
           b.type AS source_type, b.value AS source,
           jsonb_build_array(
               jsonb_build_array('擋的是', b.type_text),
               jsonb_build_array('誰擋的', CASE WHEN b.rule_id IS NULL THEN COALESCE((SELECT (p.name)::text FROM principal.vw_principal AS p WHERE p.type = 'user' AND p.employee_no = b.blocked_by LIMIT 1), b.blocked_by, '手動') ELSE '偵測規則' END),
               jsonb_build_array('開始擋', b.created_text)) AS facts,
           NULL::jsonb AS recent
      FROM block_list.vw_block_list AS b
     WHERE b.updated_at > now() - interval '30 days'
    UNION ALL
    SELECT l.id, l.part, l.at, l.level, l.who, l.what, l.result, l.go_code, l.trend_name, l.trend_unit, l.trend_key, l.trend_who, NULL, NULL, l.facts, l.recent
      FROM letter AS l
     WHERE l.type = 'event' AND l.at > now() - interval '30 days'
), listed AS (
    -- 每一種「看多久」裡的每一筆：嚴重的在上面，一樣嚴重的新的在上面
    SELECT s.range, s.range_text, s.slots, s.step, s.step_text, e.*,
           (row_number() OVER w)::integer AS position,
           (count(*) OVER (PARTITION BY s.range, e.part))::integer AS total
      FROM span AS s
      JOIN event AS e ON e.at > now() - s.step * s.slots
    WINDOW w AS (PARTITION BY s.range, e.part ORDER BY CASE e.level WHEN 'serious' THEN 0 ELSE 1 END, e.at DESC, e.id)
)
SELECT 'range'::character varying(10) AS type,
       (s.range)::character varying(10) AS range,
       (s.range_text)::character varying(20) AS range_text,
       s.position,
       NULL::character varying(20) AS part,
       NULL::character varying(60) AS id,
       NULL::text AS name,
       NULL::character varying(10) AS level,
       NULL::text AS state_text,
       NULL::character varying(10) AS unit,
       NULL::character varying(20) AS now_text,
       NULL::character varying(40) AS delta_text,
       NULL::character varying(10) AS tone,
       NULL::text AS alert,
       NULL::text AS what,
       NULL::text AS result,
       NULL::character varying(20) AS at_text,
       NULL::integer AS total,
       NULL::character varying(50) AS go_code,
       NULL::character varying(10) AS step_text,
       NULL::text AS trend_name,
       NULL::text AS chart,
       NULL::text AS facts,
       NULL::text AS recent
  FROM span AS s
UNION ALL
-- 一種功能現在怎樣：幾件嚴重、幾件注意
SELECT 'part', s.range, s.range_text, p.position, p.part, p.part, p.part_name,
       CASE WHEN c.serious > 0 THEN 'serious' WHEN c.notice > 0 THEN 'notice' ELSE 'fine' END,
       COALESCE(NULLIF(concat_ws('、', CASE WHEN c.serious > 0 THEN c.serious || ' 件嚴重' END, CASE WHEN c.notice > 0 THEN c.notice || ' 件注意' END), ''), '沒有要注意的'),
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, (c.serious + c.notice)::integer, NULL, NULL, NULL, NULL, NULL, NULL
  FROM span AS s
 CROSS JOIN part AS p
 CROSS JOIN LATERAL (SELECT count(*) FILTER (WHERE l.level = 'serious') AS serious, count(*) FILTER (WHERE l.level = 'notice') AS notice
                       FROM listed AS l WHERE l.range = s.range AND l.part = p.part) AS c
UNION ALL
-- 一件事：現在多少、跟前一段比、要注意的原因、長條圖
SELECT 'tile', s.range, s.range_text, t.position, t.part, t.key, t.name, NULL, NULL, t.unit,
       COALESCE(to_char(f.now, 'FM999,999,990'), '—'),
       CASE WHEN f.now IS NULL THEN '這一段沒有信'
            WHEN f.before IS NULL THEN '前一段沒有信'
            WHEN f.now = f.before THEN '跟前一段一樣'
            WHEN f.before = 0 THEN '前一段是 0'
            ELSE CASE WHEN f.now > f.before THEN '▲ 多 ' ELSE '▼ 少 ' END || GREATEST(1, round(abs(f.now - f.before) / f.before * 100)) || '%，跟前一段比' END,
       CASE WHEN t.up = 'plain' OR f.now IS NULL OR COALESCE(f.before, 0) = 0 OR f.now = f.before THEN 'plain' WHEN f.now > f.before THEN 'bad' ELSE 'good' END,
       CASE WHEN t.key = 'blocked' AND f.before > 0 AND f.now > f.before * 1.2 THEN '比前一段多兩成以上'
            WHEN t.key = 'failed' AND f.before > 0 AND f.now >= f.before * 2 THEN '是前一段的兩倍以上'
            WHEN t.key = 'stuck' AND f.now > 0 THEN '有信寄不出去'
            WHEN t.key = 'wait' AND f.now > 60 THEN '超過 1 分鐘' END,
       NULL, NULL, NULL, NULL, NULL, s.step_text, NULL, (g.chart)::text, NULL, NULL
  FROM span AS s
 CROSS JOIN tile AS t
 CROSS JOIN LATERAL (
        SELECT event_log.chart(array_agg(m.at), array_agg(m.amount), s.slots, s.step, t.mean) AS chart
          FROM (
                -- 站台擋下來的請求：擋在登入之前，所以沒有是誰
                SELECT e.created_at AS at, 1::numeric AS amount FROM event_log.event_log AS e
                 WHERE t.key = 'blocked' AND e.type = 'request' AND e.status_code = 403 AND e.employee_no IS NULL AND e.created_at > now() - s.step * s.slots * 2
                UNION ALL
                SELECT b.blocked_at, 1 FROM block_list.vw_block_list AS b WHERE t.key = 'sources' AND b.blocked_at > now() - s.step * s.slots * 2
                UNION ALL
                SELECT e.created_at, 1 FROM event_log.event_log AS e WHERE t.key = 'failed' AND e.type = 'login_failed' AND e.created_at > now() - s.step * s.slots * 2
                UNION ALL
                SELECT l.at, l.amount FROM letter AS l WHERE l.type = 'mark' AND l.key = t.key AND l.at > now() - s.step * s.slots * 2
               ) AS m) AS g
 CROSS JOIN LATERAL (SELECT (g.chart ->> 'now')::numeric AS now, (g.chart ->> 'before')::numeric AS before) AS f
UNION ALL
-- 要注意的一筆
SELECT 'event', l.range, l.range_text, l.position, l.part, l.id, l.who, l.level, CASE l.level WHEN 'serious' THEN '嚴重' ELSE '注意' END,
       NULL, NULL, NULL, NULL, NULL, l.what, l.result, to_char(l.at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), l.total, l.go_code, NULL, NULL, NULL, NULL, NULL
  FROM listed AS l
UNION ALL
-- 那一筆的現況、走勢、最近的事件
SELECT 'detail', l.range, l.range_text, l.position, l.part, l.id, l.who, l.level, CASE l.level WHEN 'serious' THEN '嚴重' ELSE '注意' END,
       l.trend_unit, NULL, NULL, NULL, NULL, l.what, l.result, to_char(l.at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), l.total, l.go_code, l.step_text, l.trend_name,
       (g.chart)::text, (l.facts || COALESCE(k.place, '[]'::jsonb))::text, (COALESCE(l.recent, k.recent, '[]'::jsonb))::text
  FROM listed AS l
  LEFT JOIN LATERAL (
        -- 一個來源在紀錄裡的每一件：IP、帳號用索引找，其他的照同名的那一欄比
        SELECT array_agg(e.created_at) FILTER (WHERE e.type = 'request' AND e.created_at > now() - l.step * l.slots) AS at,
               (SELECT jsonb_agg(jsonb_build_array(to_char(r.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), r.text) ORDER BY r.created_at DESC)
                  FROM unnest((array_agg(e.created_at ORDER BY e.created_at DESC))[1:5],
                              (array_agg(CASE e.type WHEN 'request' THEN concat_ws('，', '打了 ' || left(e.path, 120), '回 ' || e.status_code) WHEN 'login_failed' THEN '登入失敗' WHEN 'login_blocked' THEN '在黑名單上，沒有放行' WHEN 'login_leaked' THEN '密碼在外洩資料裡，沒有放行' WHEN 'login' THEN '登入' WHEN 'logout_all' THEN '登出所有裝置'
                                             WHEN 'device_request' THEN '新裝置等核准' WHEN 'join_request' THEN '第一台裝置等設定連結' WHEN 'device_add' THEN '核准一台新裝置' WHEN 'device_join' THEN '用設定連結加入裝置' WHEN 'device_reject' THEN '沒有核准新裝置' WHEN 'device_revoke' THEN '登出一台裝置'
                                             WHEN 'mcp_grant' THEN '授權一個 Claude 連線' WHEN 'mcp_revoke' THEN '撤銷一個 Claude 連線' WHEN 'step_up' THEN '再驗證一次' WHEN 'account_change' THEN '改了帳號資料' WHEN 'vault_unlock' THEN '解鎖密碼庫' WHEN 'vault_reveal' THEN '看了一項密碼'
                                             WHEN 'form_submit' THEN '送出表單' WHEN 'error' THEN '站台出錯' WHEN 'change' THEN '改了一筆資料' ELSE '其他紀錄（' || e.type || '）' END ORDER BY e.created_at DESC))[1:5]) AS r(created_at, text)) AS recent,
               jsonb_build_array(
                   jsonb_build_array('國家', COALESCE((array_agg(e.country ORDER BY e.created_at DESC) FILTER (WHERE e.country IS NOT NULL))[1], '—')),
                   jsonb_build_array('網路', COALESCE('AS' || (array_agg(e.asn ORDER BY e.created_at DESC) FILTER (WHERE e.asn IS NOT NULL))[1], '—'))) AS place
          FROM (SELECT i.type, i.created_at, i.path, i.status_code, i.country, i.asn FROM event_log.event_log AS i WHERE i.ip_address = CASE WHEN l.source_type = 'ip' THEN l.source::inet END
                UNION ALL
                SELECT i.type, i.created_at, i.path, i.status_code, i.country, i.asn FROM event_log.event_log AS i WHERE i.employee_no = CASE WHEN l.source_type = 'account' THEN l.source END
                UNION ALL
                SELECT i.type, i.created_at, i.path, i.status_code, i.country, i.asn FROM event_log.event_log AS i
                 WHERE l.source_type NOT IN ('ip', 'account') AND i.created_at > now() - interval '30 days'
                   AND CASE WHEN l.source_type = 'network' THEN i.ip_address <<= l.source::inet ELSE to_jsonb(i) ->> l.source_type = l.source END) AS e
        HAVING l.source IS NOT NULL) AS k ON true
 CROSS JOIN LATERAL (
        SELECT event_log.chart(array_agg(m.at), array_agg(m.amount), l.slots, l.step, false) AS chart
          FROM (SELECT u.at, 1::numeric AS amount FROM unnest(k.at) AS u(at)
                UNION ALL
                SELECT w.at, w.amount FROM letter AS w WHERE w.type = 'mark' AND w.key = l.trend_key AND (l.trend_who IS NULL OR w.who = l.trend_who) AND w.at > now() - l.step * l.slots) AS m) AS g
UNION ALL
-- 能處理一種功能的每一頁
SELECT 'place', NULL, NULL, p.position, p.part, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, p.go_code, NULL, NULL, NULL, NULL, NULL
  FROM (VALUES ('security', 1, 'manage-ban'), ('security', 2, 'manage-org-people'), ('mail', 1, 'manage-mail-letters')) AS p(part, position, go_code);

COMMENT ON VIEW event_log.vw_watch IS '監控台畫面上的每一樣東西，照「看多久」各算一份；數字都從發生過的事算。';
COMMENT ON COLUMN event_log.vw_watch.type IS 'range＝一種「看多久」；part＝一種功能現在怎樣；tile＝一件事的數字和長條圖；event＝要注意的一筆；detail＝那一筆的現況、走勢、最近的事件；place＝能處理一種功能的一頁。';
COMMENT ON COLUMN event_log.vw_watch.range IS '看多久：1h、24h、7d、30d；[place] 是空的。';
COMMENT ON COLUMN event_log.vw_watch.range_text IS '看多久在畫面上的字，例：近 24 小時。';
COMMENT ON COLUMN event_log.vw_watch.position IS '在畫面上排第幾個，從 1 開始；[event][detail] 嚴重的在前面，一樣嚴重的新的在前面。';
COMMENT ON COLUMN event_log.vw_watch.part IS '哪一種功能：mail＝寄信；security＝資安。';
COMMENT ON COLUMN event_log.vw_watch.id IS '[part][tile] 代號；[event][detail] 那一筆的編號。';
COMMENT ON COLUMN event_log.vw_watch.name IS '[part][tile] 名稱；[event][detail] 是誰、哪一個來源、哪一封信。';
COMMENT ON COLUMN event_log.vw_watch.level IS '[part][event][detail] serious＝嚴重；notice＝注意；fine＝沒有要注意的。';
COMMENT ON COLUMN event_log.vw_watch.state_text IS '[part] 幾件嚴重、幾件注意；[event][detail] 嚴重、注意。';
COMMENT ON COLUMN event_log.vw_watch.unit IS '[tile][detail] 長條圖的單位。';
COMMENT ON COLUMN event_log.vw_watch.now_text IS '[tile] 這一段多少。';
COMMENT ON COLUMN event_log.vw_watch.delta_text IS '[tile] 跟前一段一樣長的時間比。';
COMMENT ON COLUMN event_log.vw_watch.tone IS '[tile] 變化是 bad＝變壞；good＝變好；plain＝看不出好壞。';
COMMENT ON COLUMN event_log.vw_watch.alert IS '[tile] 要注意的原因，不用注意是空的。';
COMMENT ON COLUMN event_log.vw_watch.what IS '[event][detail] 發生什麼事。';
COMMENT ON COLUMN event_log.vw_watch.result IS '[event][detail] 處理結果。';
COMMENT ON COLUMN event_log.vw_watch.at_text IS '[event][detail] 什麼時候，台北時間。';
COMMENT ON COLUMN event_log.vw_watch.total IS '[part][event][detail] 這一種功能要注意的共幾筆。';
COMMENT ON COLUMN event_log.vw_watch.go_code IS '[event][detail][place] 能處理的那一頁在目錄上的代碼；在監控台的設定處理的是「設定」那顆按鈕的代碼；沒有是空的。';
COMMENT ON COLUMN event_log.vw_watch.step_text IS '[tile][detail] 一根長條是多久。';
COMMENT ON COLUMN event_log.vw_watch.trend_name IS '[detail] 它的走勢圖叫什麼。';
COMMENT ON COLUMN event_log.vw_watch.chart IS '[tile][detail] 長條圖，JSON：event_log.chart 回的那一份。';
COMMENT ON COLUMN event_log.vw_watch.facts IS '[detail] 現況，JSON：一項一組，名稱、值。';
COMMENT ON COLUMN event_log.vw_watch.recent IS '[detail] 最近的事件，JSON：一件一組，時間、做了什麼，新的在前面。';

GRANT SELECT ON event_log.vw_watch TO kunigo;

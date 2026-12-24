-- 防火牆：該放上 Cloudflare 的每一樣和它放上去了沒，黑名單每一筆、偵測規則每一條在 Kunigo 和 Cloudflare 有沒有在擋
CREATE VIEW firewall.vw_firewall WITH (security_invoker = true) AS
WITH edge AS MATERIALIZED (
    SELECT c.cf_account_id, c.reachable, c.usable, c.changed_at, c.mark,
           (CASE WHEN c.link = 'none' THEN '未連接' WHEN NOT c.is_active THEN '停用' WHEN c.link = 'refused' AND NOT c.reachable THEN '要重新連接' END) AS shut
      FROM connection.vw_connection AS c
     WHERE (c.type)::text = 'cloudflare'
), named AS MATERIALIZED (
    SELECT COALESCE((SELECT f.list_name FROM edge AS e JOIN firewall.firewall AS f ON (f.type)::text = 'pick' AND f.cf_account_id = e.cf_account_id ORDER BY f.id DESC LIMIT 1), 'kunigo_block')::text AS list_name
), site AS MATERIALIZED (
    SELECT brand.host_of(b.site) AS host FROM brand.vw_brand AS b
), login AS MATERIALIZED (
    SELECT f.path FROM firewall.firewall AS f WHERE (f.type)::text = 'login' ORDER BY f.id DESC LIMIT 1
), done AS NOT MATERIALIZED (
    SELECT s.code, s.attempt, s.hash, s.made_at, r.created_at AS ended_at
      FROM edge AS e
      JOIN firewall.firewall AS r ON (r.type)::text = 'result' AND (r.outcome)::text = 'done' AND r.cf_account_id = e.cf_account_id
      JOIN firewall.firewall AS s ON (s.type)::text = 'start' AND s.code = r.code AND s.attempt = r.attempt
), zone AS MATERIALIZED (
    SELECT z.zone_id, z.zone_name, COALESCE(z.fits AND rank() OVER (ORDER BY z.fits DESC NULLS LAST, length(z.zone_name) DESC) = 1, false) AS is_site
      FROM (SELECT f.zone_id, f.zone_name, right('.' || (SELECT s.host FROM site AS s), length(f.zone_name) + 1) = '.' || f.zone_name AS fits
              FROM firewall.firewall AS f
             WHERE (f.type)::text = 'zone' AND (f.code)::text = 'zones'
               AND f.attempt = (SELECT d.attempt FROM done AS d WHERE (d.code)::text = 'zones' ORDER BY d.attempt DESC LIMIT 1)) AS z
), live AS MATERIALIZED (
    SELECT b.id, b.type, b.value, b.reason, b.expires_at, b.updated_at,
           (CASE WHEN b.type IN ('ip', 'network') THEN 'list' WHEN b.type IN ('country', 'user_agent', 'path') THEN 'rules' END) AS holds
      FROM block_list.vw_block_list AS b
     WHERE (b.state)::text = 'blocked'
), watched AS MATERIALIZED (
    SELECT r.id, r.title, r.condition, r.count_text, r.does_text, r.window_seconds, r.max_count, r.group_by, r.split_by, r.count_by, r.blocks, r.hold_seconds, r.parsed,
           (CASE WHEN r.blocks AND r.max_count = 1 AND r.count_by IS NULL AND NOT r.new_device_only THEN
                (SELECT CASE WHEN bool_and(g.text IS NOT NULL) THEN string_agg(g.text, ' or ' ORDER BY g.seat) END
                   FROM (SELECT o.seat, CASE WHEN bool_and(s.spot IS NOT NULL) THEN string_agg(CASE WHEN t.one ->> 'compare' = 'contains'
                                                 THEN format('(lower(%s) contains %s or lower(url_decode(%s)) contains %s)', s.spot, v.text, s.spot, v.text) ELSE format('(lower(%s) eq %s)', s.spot, v.text) END, ' and ' ORDER BY t.seat) END AS text
                           FROM jsonb_array_elements(r.parsed) WITH ORDINALITY AS o(terms, seat)
                          CROSS JOIN LATERAL jsonb_array_elements(o.terms) WITH ORDINALITY AS t(one, seat)
                          CROSS JOIN LATERAL (SELECT to_json(lower(t.one ->> 'value'))::text AS text) AS v
                          CROSS JOIN LATERAL (SELECT CASE WHEN t.one ->> 'compare' IN ('=', 'contains') AND NOT (t.one ->> 'not')::boolean AND jsonb_typeof(t.one -> 'value') = 'string' THEN
                                                         CASE t.one ->> 'field' WHEN 'path' THEN 'raw.http.request.uri.path' WHEN 'query' THEN 'raw.http.request.uri.query' WHEN 'user_agent' THEN 'http.user_agent' END END AS spot) AS s
                          GROUP BY o.seat) AS g) END) AS expression
      FROM detection_rule.vw_detection_rule AS r
), flood AS MATERIALIZED (
    SELECT w.window_seconds, w.max_count, w.hold_seconds
      FROM watched AS w
     WHERE w.blocks AND (w.group_by)::text = 'ip' AND w.count_by IS NULL AND w.max_count > 1 AND w.hold_seconds IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM jsonb_path_query(w.parsed, '$[*][*]') AS t(one) WHERE t.one ->> 'field' NOT IN ('type', 'kind')) AND EXISTS (SELECT 1 FROM jsonb_path_query(w.parsed, '$[*][*]') AS t(one) WHERE t.one ->> 'value' = 'request' AND NOT (t.one ->> 'not')::boolean)
     ORDER BY w.id LIMIT 1
), held AS MATERIALIZED (
    SELECT concat_ws(' or ',
               (SELECT '(ip.src in $' || n.list_name || ')' FROM named AS n WHERE EXISTS (SELECT 1 FROM edge AS e CROSS JOIN done AS d WHERE (d.code)::text = 'list' AND NOT EXISTS (SELECT 1 FROM firewall.firewall AS f WHERE (f.type)::text = 'list' AND f.cf_account_id = e.cf_account_id AND f.attempt > d.attempt))),
               (SELECT '(ip.src.country in {' || string_agg((to_json(l.value))::text, ' ' ORDER BY l.value) || '})' FROM live AS l WHERE (l.type)::text = 'country'),
               (SELECT '(http.user_agent in {' || string_agg((to_json(l.value))::text, ' ' ORDER BY l.value) || '})' FROM live AS l WHERE (l.type)::text = 'user_agent'),
               (SELECT '(http.request.uri.path in {' || string_agg((to_json(l.value))::text, ' ' ORDER BY l.value) || '})' FROM live AS l WHERE (l.type)::text = 'path')) AS block,
           (SELECT string_agg(w.expression, ' or ' ORDER BY w.id) FROM watched AS w WHERE w.expression IS NOT NULL) AS detect
), signal(name, expression) AS (
    VALUES ('city', 'ip.src.city'), ('region', 'ip.src.region'), ('region-code', 'ip.src.region_code'), ('postal-code', 'ip.src.postal_code'), ('metro-code', 'ip.src.metro_code'), ('continent', 'ip.src.continent'),
           ('latitude', 'ip.src.lat'), ('longitude', 'ip.src.lon'), ('timezone', 'ip.src.timezone.name'),
           ('tls-version', 'cf.tls_version'), ('tls-cipher', 'cf.tls_cipher'), ('tls-ciphers-sha1', 'cf.tls_client_ciphers_sha1'), ('tls-extensions-sha1', 'cf.tls_client_extensions_sha1'),
           ('tcp-rtt', 'to_string(cf.timings.client_tcp_rtt_msec)'), ('quic-rtt', 'to_string(cf.timings.client_quic_rtt_msec)'), ('http-version', 'http.request.version'), ('time', 'to_string(http.request.timestamp.msec)'),
           ('is-eu', NULL), ('bot-score', NULL), ('ja3', NULL), ('ja4', NULL), ('verified-bot', NULL), ('verified-bot-category', NULL)
), wish AS (
    SELECT 'zones' AS code, 'zones' AS kind, 1 AS position, '網域' AS name, '這個帳號底下的每一個網域都套用擋黑名單和請求內容的規則' AS note, NULL::text AS zone_id, NULL::text AS zone_name,
           NOT e.usable AS bare, interval '1 hour' AS every, '{}'::jsonb AS payload
      FROM edge AS e
    UNION ALL
    SELECT 'list', 'list', 2, 'IP 清單', '黑名單上的 IP、網段整份寫入這一份清單（' || n.list_name || '）', NULL, NULL,
           NOT e.usable, interval '1 day',
           jsonb_build_object('name', n.list_name, 'description', 'Kunigo 黑名單',
                              'items', COALESCE((SELECT jsonb_agg(jsonb_build_object('ip', l.value, 'comment', left(l.reason, 500)) ORDER BY l.value) FROM live AS l WHERE l.holds = 'list' AND e.usable), '[]'::jsonb))
      FROM edge AS e CROSS JOIN named AS n
    UNION ALL
    SELECT 'rules:' || z.zone_id, 'rules', 4, z.zone_name, '擋黑名單和擋請求內容的規則', z.zone_id, z.zone_name,
           NOT e.usable, interval '1 day',
           jsonb_build_object('phase', 'http_request_firewall_custom', 'rules', COALESCE((
               SELECT jsonb_agg(jsonb_build_object('ref', r.ref, 'description', r.description, 'expression', r.expression, 'action', 'block', 'enabled', true) ORDER BY r.ref)
                 FROM (SELECT 'kunigo_block' AS ref, 'Kunigo 黑名單' AS description, h.block AS expression FROM held AS h
                       UNION ALL
                       SELECT 'kunigo_detect', 'Kunigo 偵測規則：請求內容', h.detect FROM held AS h) AS r
                WHERE r.expression <> '' AND e.usable), '[]'::jsonb))
      FROM edge AS e CROSS JOIN zone AS z
    UNION ALL
    SELECT 'managed:' || z.zone_id, 'rules', 5, z.zone_name, 'Cloudflare 免費的受管規則', z.zone_id, z.zone_name,
           NOT (e.usable AND z.is_site), interval '1 day',
           jsonb_build_object('phase', 'http_request_firewall_managed', 'execute', 'Cloudflare Managed Free Ruleset', 'rules',
               CASE WHEN e.usable AND z.is_site THEN jsonb_build_array(jsonb_build_object('ref', 'kunigo_managed', 'description', 'Kunigo 開的受管規則', 'expression', 'true', 'action', 'execute', 'enabled', true)) ELSE '[]'::jsonb END)
      FROM edge AS e CROSS JOIN zone AS z
    UNION ALL
    SELECT 'rate:' || z.zone_id, 'rules', 6, z.zone_name, format('登入頁的速率限制：同一個 IP %s 秒內滿 %s 個請求，擋 %s 秒', l.window_seconds, l.max_count, l.hold_seconds), z.zone_id, z.zone_name,
           NOT (e.usable AND z.is_site), interval '1 day',
           jsonb_build_object('phase', 'http_ratelimit', 'rules',
               CASE WHEN e.usable AND z.is_site THEN jsonb_build_array(jsonb_build_object('ref', 'kunigo_login', 'description', 'Kunigo 登入頁的速率限制', 'action', 'block', 'enabled', true,
                       'expression', format('(http.request.uri.path contains %s)', to_json(o.path)),
                       'ratelimit', jsonb_build_object('characteristics', jsonb_build_array('cf.colo.id', 'ip.src'), 'period', l.window_seconds, 'requests_per_period', l.max_count - 1, 'mitigation_timeout', l.hold_seconds))) ELSE '[]'::jsonb END)
      FROM edge AS e CROSS JOIN zone AS z CROSS JOIN login AS o CROSS JOIN flood AS l
    UNION ALL
    SELECT 'signals:' || z.zone_id, 'rules', 7, z.zone_name, '訪客的線索：每個請求帶上訪客的城市、TLS 指紋', z.zone_id, z.zone_name,
           NOT (e.usable AND z.is_site), interval '1 day',
           jsonb_build_object('phase', 'http_request_late_transform', 'rules',
               CASE WHEN e.usable AND z.is_site THEN jsonb_build_array(jsonb_build_object('ref', 'kunigo_signals', 'description', '訪客的線索', 'action', 'rewrite', 'enabled', true, 'position', jsonb_build_object('index', 1),
                       'expression', format('(http.host eq %s)', to_json(s.host)),
                       'action_parameters', jsonb_build_object('headers', (
                           SELECT jsonb_object_agg('x-edge-' || h.name, CASE WHEN h.expression IS NULL THEN jsonb_build_object('operation', 'remove') ELSE jsonb_build_object('operation', 'set', 'expression', h.expression) END)
                                  || jsonb_build_object('x-edge-mark', jsonb_build_object('operation', 'set', 'value', e.mark))
                             FROM signal AS h)))) ELSE '[]'::jsonb END)
      FROM edge AS e CROSS JOIN zone AS z CROSS JOIN site AS s
), work AS MATERIALIZED (
    SELECT w.*, md5((w.payload)::text) AS hash, d.hash AS done_hash, CASE WHEN d.made_at > e.changed_at THEN d.made_at END AS done_made_at, d.ended_at AS done_at, t.attempt, t.hash AS tried_hash, t.outcome, t.reason, t.is_running, t.expires_at,
           COALESCE(t.outcome <> 'done' AND NOT t.is_running, false) AS is_failed,
           t.ended_at + CASE t.outcome WHEN 'refused' THEN interval '10 minutes' ELSE interval '1 minute' END AS retry_at,
           t.started_at < e.changed_at AS is_before
      FROM wish AS w
     CROSS JOIN edge AS e
      LEFT JOIN LATERAL (SELECT d.* FROM done AS d WHERE (d.code)::text = w.code ORDER BY d.attempt DESC LIMIT 1) AS d ON true
      LEFT JOIN LATERAL (SELECT s.attempt, s.hash, COALESCE(r.outcome, 'lost')::text AS outcome, r.reason, s.created_at AS started_at, COALESCE(r.created_at, s.expires_at) AS ended_at, s.expires_at,
                                r.id IS NULL AND s.expires_at > now() AS is_running
                           FROM firewall.firewall AS s
                           LEFT JOIN firewall.firewall AS r ON (r.type)::text = 'result' AND r.code = s.code AND r.attempt = s.attempt
                          WHERE (s.type)::text = 'start' AND (s.code)::text = w.code
                          ORDER BY s.attempt DESC LIMIT 1) AS t ON true
), placed AS MATERIALIZED (
    SELECT w.*,
           (CASE WHEN w.done_hash = w.hash AND NOT w.is_failed THEN 'on' WHEN w.is_failed AND w.outcome = 'refused' THEN 'refused' ELSE 'wait' END) AS state,
           COALESCE((SELECT e.reachable FROM edge AS e) AND w.is_running IS NOT TRUE
             AND (CASE WHEN w.bare THEN w.done_hash <> w.hash ELSE w.done_hash IS DISTINCT FROM w.hash OR w.is_failed OR w.done_at < now() - w.every END)
             AND (NOT w.is_failed OR w.tried_hash <> w.hash OR w.is_before OR w.retry_at <= now()), false) AS due
      FROM work AS w
), side AS MATERIALIZED (
    SELECT (SELECT e.shut FROM edge AS e) AS shut,
           (SELECT count(*) FROM zone) AS zones,
           EXISTS (SELECT 1 FROM done AS d WHERE (d.code)::text = 'zones') AS is_read,
           (SELECT p.reason FROM placed AS p WHERE p.code = 'zones' AND p.state = 'refused') AS zones_reason,
           (SELECT p.reason FROM placed AS p WHERE p.code = 'list' AND p.state = 'refused') AS list_reason,
           (SELECT p.state = 'on' FROM placed AS p WHERE p.code = 'list') AS list_on,
           (SELECT p.done_made_at FROM placed AS p WHERE p.code = 'list') AS list_made_at,
           (SELECT min(d.made_at) FROM done AS d WHERE (d.code)::text = 'list') AS list_first_at,
           (SELECT string_agg(p.zone_name || '：' || p.reason, '；' ORDER BY p.zone_name) FROM placed AS p WHERE p.code LIKE 'rules:%' AND p.state = 'refused') AS rules_reason,
           (SELECT bool_and(p.state = 'on') FROM placed AS p WHERE p.code LIKE 'rules:%') AS rules_on,
           (SELECT CASE WHEN bool_and(p.done_made_at IS NOT NULL) THEN min(p.done_made_at) END FROM placed AS p WHERE p.code LIKE 'rules:%') AS rules_made_at
), seen AS (
    SELECT 'entry' AS type, l.id, l.holds, l.updated_at, NULL::text AS name, NULL::text AS note, NULL::text AS kunigo_text, '只有 Kunigo' AS alone FROM live AS l
    UNION ALL
    SELECT 'rule', w.id, CASE WHEN w.expression IS NOT NULL THEN 'rules' END, NULL, (w.title)::text, w.condition, w.count_text || '，' || w.does_text, CASE WHEN w.blocks THEN '只有 Kunigo' ELSE '不用擋' END
      FROM watched AS w
), told AS (
    SELECT n.*,
           CASE WHEN n.holds IS NULL THEN 'kunigo'
                WHEN s.shut IS NOT NULL THEN 'shut'
                WHEN s.zones_reason IS NOT NULL OR s.rules_reason IS NOT NULL OR (n.holds = 'list' AND s.list_reason IS NOT NULL) OR (s.is_read AND s.zones = 0) THEN 'refused'
                WHEN n.holds = 'rules' AND (s.rules_on OR n.updated_at <= s.rules_made_at) THEN 'on'
                WHEN n.holds = 'list' AND (s.list_on OR n.updated_at <= s.list_made_at) AND (s.rules_on OR s.rules_made_at > s.list_first_at) THEN 'on'
                ELSE 'wait' END AS state,
           s.shut, COALESCE(s.zones_reason, CASE WHEN n.holds = 'list' THEN 'Cloudflare 上建不了 IP 清單：' || s.list_reason END, s.rules_reason, '帳號底下還沒有網域') AS reason
      FROM seen AS n CROSS JOIN side AS s
)
SELECT (CASE WHEN p.bare THEN 'clear' ELSE 'work' END) AS type, p.code, p.kind, p.position, NULL::integer AS item_id, p.name, p.note, NULL::text AS kunigo_text, NULL::text AS place_text, p.state,
       (CASE WHEN s.shut IS NOT NULL THEN s.shut
             WHEN p.state = 'refused' AND p.kind = 'list' THEN 'Cloudflare 上建不了 IP 清單：' || p.reason
             WHEN p.state = 'refused' THEN p.reason
             WHEN p.kind = 'zones' AND s.is_read THEN COALESCE((SELECT string_agg(z.zone_name, '、' ORDER BY z.zone_name) FROM zone AS z), '帳號底下還沒有網域')
             WHEN p.state = 'wait' THEN '正在放上去'
             WHEN p.kind = 'list' THEN jsonb_array_length(p.payload -> 'items') || ' 個 IP 和網段'
             WHEN p.code LIKE 'signals:%' THEN '放上去了'
             ELSE '擋著' END) AS state_text,
       p.due, p.payload, p.hash, COALESCE(p.attempt, 0) + 1 AS attempt, now() AS made_at, now() + interval '3 minutes' AS expires_at, e.cf_account_id, p.zone_id, NULL::timestamp with time zone AS wake_at
  FROM placed AS p CROSS JOIN side AS s CROSS JOIN edge AS e
UNION ALL
SELECT 'work', 'site', NULL, 5, NULL, '登入頁的防護、訪客的線索', 'Cloudflare 免費的受管規則、登入頁的速率限制、訪客的線索，放在站台網址的那個網域', NULL, NULL, 'refused', '站台網址不在這個 Cloudflare 帳號的網域底下',
       false, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
  FROM side AS s CROSS JOIN edge AS e
 WHERE e.usable AND s.is_read AND NOT EXISTS (SELECT 1 FROM zone AS z WHERE z.is_site)
UNION ALL
SELECT 'work', p.code, 'choice', 3, NULL, (f.list_name)::text, '裡面有 ' || f.item_count || ' 個 IP 和網段', NULL, NULL, 'choice', '可以給 Kunigo 用',
       false, NULL, NULL, NULL, NULL, NULL, f.cf_account_id, NULL, NULL
  FROM placed AS p CROSS JOIN edge AS e
  JOIN firewall.firewall AS f ON (f.type)::text = 'list' AND f.code = p.code AND f.attempt = p.attempt AND f.cf_account_id = e.cf_account_id
 WHERE p.code = 'list' AND p.state = 'refused' AND e.usable
UNION ALL
SELECT t.type, NULL, t.holds, NULL, t.id, t.name, t.note, t.kunigo_text,
       (CASE WHEN t.type = 'entry' THEN CASE t.state WHEN 'kunigo' THEN '只有 Kunigo' WHEN 'on' THEN 'Kunigo、Cloudflare' ELSE 'Kunigo，Cloudflare ' || CASE t.state WHEN 'shut' THEN t.shut WHEN 'refused' THEN '放不上去：' || t.reason ELSE '正在放上去' END END END), t.state,
       (CASE t.state WHEN 'kunigo' THEN t.alone WHEN 'shut' THEN t.shut WHEN 'refused' THEN t.reason WHEN 'on' THEN '擋著' ELSE '正在放上去' END),
       false, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
  FROM told AS t
UNION ALL
SELECT 'wake', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false, NULL, NULL, NULL, NULL, NULL, NULL, NULL, min(l.expires_at)
  FROM live AS l
 WHERE l.holds IS NOT NULL
HAVING min(l.expires_at) IS NOT NULL;

COMMENT ON VIEW firewall.vw_firewall IS '防火牆。work＝要放上 Cloudflare 的一樣東西：內容、放上去了沒、現在該不該放；clear＝要從 Cloudflare 拿掉的一樣；Kunigo.EdgeJob 照這兩種放，監控台的設定列 work；entry＝黑名單還擋著的一筆，rule＝啟用中的一條偵測規則，各在 Cloudflare 有沒有在擋；wake＝下一筆黑名單到期的時刻，那時內容會變。';

COMMENT ON COLUMN firewall.vw_firewall.code IS '[work、clear] 哪一樣，同 firewall.code；site＝站台網址不在帳號的網域底下，登入頁的防護、訪客的線索放不上去。';

COMMENT ON COLUMN firewall.vw_firewall.kind IS '[work、clear] 怎麼放：zones＝讀帳號底下的網域；list＝換掉整份 IP 清單；rules＝換掉一個網域的一個階段裡 ref 是 kunigo_ 開頭的規則；choice＝不用放，IP 清單建不起來時帳號裡現有的一份，管理員可以選來用。[entry、rule] 靠哪一樣擋：list、rules；Cloudflare 做不到的是空的。';

COMMENT ON COLUMN firewall.vw_firewall.position IS '[work、clear] 放的先後，也是畫面上的先後。';

COMMENT ON COLUMN firewall.vw_firewall.item_id IS '[entry] 黑名單那一筆的編號；[rule] 偵測規則的編號。';

COMMENT ON COLUMN firewall.vw_firewall.name IS '[work、rule] 畫面上的名稱。';

COMMENT ON COLUMN firewall.vw_firewall.note IS '[work、clear] 它做什麼；[rule] 看什麼。';

COMMENT ON COLUMN firewall.vw_firewall.kunigo_text IS '[rule] Kunigo 中了這一條時做什麼。';

COMMENT ON COLUMN firewall.vw_firewall.state IS '在 Cloudflare 的狀態：on＝放上去了；wait＝正在放；refused＝Cloudflare 不接受；shut＝沒連接、停用、要重新連接；choice＝可以選來用的 IP 清單；kunigo＝Cloudflare 做不到、或只寄信不用擋。';

COMMENT ON COLUMN firewall.vw_firewall.state_text IS '在 Cloudflare 的狀態，畫面上的字。';

COMMENT ON COLUMN firewall.vw_firewall.place_text IS '[entry] 封鎖位置：Kunigo、Cloudflare，還是只有 Kunigo；Cloudflare 還沒在擋的寫原因。';

COMMENT ON COLUMN firewall.vw_firewall.due IS '[work、clear] 現在該放：內容變了、上一次沒放成而且該再試了、放上去超過一天（網域是一小時）要再對一次。';

COMMENT ON COLUMN firewall.vw_firewall.payload IS '[work、clear] 要放的內容：list 是 name、description、items；rules 是 phase、rules，要套用受管規則的另有 execute（那一份規則的名稱）；規則、清單是空的就是拿掉；規則寫著 position 的放在那一個位置。訪客的線索那一條裡有 Kunigo 和這個 Cloudflare 帳號才知道的一組字，不交給畫面。';

COMMENT ON COLUMN firewall.vw_firewall.attempt IS '[work、clear] 這一次是第幾次。';

COMMENT ON COLUMN firewall.vw_firewall.made_at IS '[work、clear] 內容是哪一刻的。';

COMMENT ON COLUMN firewall.vw_firewall.expires_at IS '[work、clear] 現在開始放的話，這一次的時限。';

COMMENT ON COLUMN firewall.vw_firewall.wake_at IS '[wake] 下一筆黑名單到期的時刻。';

GRANT SELECT ON firewall.vw_firewall TO kunigo, edgejob;

-- 信箱位址：要交給 Cloudflare 的每一筆、註冊用信箱頁要的列、信會進 WebMail 的公司信箱，以 type 區分
CREATE VIEW address.vw_address WITH (security_invoker = true) AS
WITH people AS MATERIALIZED (
    SELECT p.id, p.employee_no, p.name, p.english_name, p.email, p.forward_to, p.state, p.ready_at, p.suspended_at, p.deleted_at, p.created_at
      FROM principal.vw_principal AS p
     WHERE (p.type)::text = 'user'
), tried AS MATERIALIZED (
    SELECT s.id, s.action AS type, s.domain, s.local_part, s.forward_to, s.enabled, s.note, s.code, s.attempt, r.status_code, r.response,
           COALESCE((s.action)::text = 'rule' AND r.status_code BETWEEN 200 AND 299 AND r.response -> 'result' -> 'actions' -> 0 ->> 'type' = 'forward', false) AS only_forwards,
           s.created_at, COALESCE(r.created_at, s.created_at) AS updated_at, r.id IS NULL AND s.expires_at > now() AS is_running
      FROM address.address AS s
      LEFT JOIN address.address AS r ON (r.type)::text = 'result' AND (r.code)::text = (s.code)::text AND r.attempt = s.attempt
     WHERE (s.type)::text = 'start'
       AND (r.id IS NOT NULL OR NOT EXISTS (SELECT 1 FROM address.address AS n WHERE (n.type)::text = 'start' AND (n.code)::text = (s.code)::text AND n.attempt > s.attempt))
), box AS (
    SELECT m.id, m.domain, m.local_part, m.note, m.employee_no, m.actor_no, m.created_at, m.updated_at, r.id AS removed_id, r.created_at AS removed_at
      FROM address.address AS m
      LEFT JOIN LATERAL (SELECT d.id, d.created_at
                           FROM address.address AS d
                          WHERE (d.type)::text = 'mailbox_delete' AND (d.domain)::text = (m.domain)::text AND (d.local_part)::text = (m.local_part)::text AND d.created_at >= m.created_at
                          ORDER BY d.created_at, d.id
                          LIMIT 1) AS r ON true
     WHERE (m.type)::text = 'mailbox'
), owner AS (
    SELECT o.employee_no, o.name, o.email, o.forward_to, o.ready_at
      FROM people AS o
     WHERE o.state = 'ready' AND o.forward_to IS NOT NULL
), live AS (
SELECT b.id, b.domain, b.local_part, b.note, o.employee_no, o.name, b.actor_no, b.created_at, b.updated_at,
       (CASE WHEN c.live THEN 'live' WHEN l.refused THEN 'refused' ELSE 'new' END) AS state,
       (CASE WHEN c.live OR l.refused IS NOT TRUE THEN NULL
             WHEN l.status_code = 404 AND jsonb_typeof(l.response -> 'result') = 'array' THEN 'Cloudflare 上找不到這個網域'
             ELSE COALESCE(l.response -> 'errors' -> 0 ->> 'message', 'HTTP ' || l.status_code) END) AS reason
  FROM box AS b
  JOIN owner AS o ON (o.employee_no)::text = (b.employee_no)::text
  LEFT JOIN LATERAL (SELECT ((a.type)::text = 'rule' AND a.enabled AND a.status_code BETWEEN 200 AND 299 AND (a.forward_to)::text = (o.forward_to)::text) AS live
                       FROM tried AS a
                      WHERE (a.type)::text IN ('rule', 'rule_delete') AND (a.domain)::text = (b.domain)::text AND (a.local_part)::text = (b.local_part)::text
                        AND (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text = 'rule_delete' AND a.status_code = 404)) IS NOT FALSE
                      ORDER BY a.created_at DESC, a.id
                      LIMIT 1) AS c ON true
  LEFT JOIN LATERAL (SELECT a.status_code, a.response, (a.status_code NOT BETWEEN 200 AND 299) AS refused
                       FROM tried AS a
                      WHERE (a.type)::text = 'rule' AND (a.domain)::text = (b.domain)::text AND (a.local_part)::text = (b.local_part)::text AND a.created_at >= b.created_at
                      ORDER BY a.created_at DESC, a.id
                      LIMIT 1) AS l ON true
 WHERE b.removed_id IS NULL
), entered AS MATERIALIZED (
    SELECT (a.employee_no)::text AS employee_no, max(a.first_at) AS last_at
      FROM access_key.vw_access_key AS a
     WHERE (a.type)::text = 'ticket' AND (a.step)::text = 'done'
     GROUP BY a.employee_no
), last_try AS (
    SELECT a.code::text AS code, max(a.created_at) AS at
      FROM tried AS a
     GROUP BY a.code
), person AS (
    SELECT q.*,
           GREATEST(c.changed_at, q.changed_at,
                    CASE WHEN q.kind = 'person' AND q.ended IS NULL THEN (SELECT n.last_at FROM entered AS n WHERE n.employee_no = (q.employee_no)::text)
                         ELSE now() - LEAST(GREATEST(GREATEST(r.at, f.at, d.at) - q.changed_at, interval '10 minutes'), interval '1 day') END) AS retry_at
      FROM (
    SELECT 'person'::text AS kind, p.employee_no, p.name, ((p.name)::text || ' 的公司信箱') AS label, (p.email)::text AS email, p.forward_to, p.state,
           split_part((p.email)::text, '@', 1) AS local_part,
           split_part((p.email)::text, '@', 2) AS domain,
           CASE p.state WHEN 'suspended' THEN '停用' WHEN 'deleted' THEN '刪除' END AS ended,
           COALESCE(p.deleted_at, p.suspended_at, p.ready_at, p.created_at) AS changed_at
      FROM people AS p
     WHERE p.english_name IS NOT NULL AND p.email IS NOT NULL AND p.forward_to IS NOT NULL
       AND p.state IN ('ready', 'suspended', 'deleted')
    UNION ALL
    SELECT 'mailbox', o.employee_no, o.name, ((o.name)::text || ' 的註冊用信箱'), ((b.local_part)::text || '@' || (b.domain)::text), o.forward_to, s.state,
           (b.local_part)::text, (b.domain)::text,
           CASE s.state WHEN 'deleted' THEN '刪除' END,
           s.changed_at
      FROM box AS b
      JOIN people AS o ON (o.employee_no)::text = (b.employee_no)::text AND o.forward_to IS NOT NULL
     CROSS JOIN LATERAL (SELECT k.state,
                                CASE k.state WHEN 'ready' THEN b.created_at
                                     ELSE GREATEST(b.created_at, COALESCE(b.removed_at, o.deleted_at, o.suspended_at, b.created_at)) END AS changed_at
                           FROM (SELECT CASE WHEN o.state = 'ready' AND (b.removed_at IS NULL OR b.removed_at > now() - make_interval(secs => public.undo_seconds()))
                                             THEN 'ready' ELSE 'deleted' END AS state) AS k) AS s) AS q
     CROSS JOIN (SELECT max(v.changed_at) AS changed_at FROM connection.vw_connection AS v WHERE (v.type)::text = 'cloudflare') AS c
      LEFT JOIN last_try AS r ON r.code = 'rule:' || q.local_part || '@' || q.domain
      LEFT JOIN last_try AS f ON q.kind = 'person' AND f.code = 'forward:' || q.local_part || '@' || q.domain
      LEFT JOIN last_try AS d ON q.kind = 'person' AND d.code = 'destination:' || q.forward_to
), attempt AS (
    SELECT a.id, a.type, a.domain, a.local_part, a.forward_to, a.enabled, a.only_forwards, a.created_at, a.updated_at,
           a.response -> 'result' ->> 'id' AS cloudflare_id,
           (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text IN ('rule_delete', 'destination_delete') AND a.status_code = 404)) AS succeeded
      FROM tried AS a
     WHERE (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text IN ('rule_delete', 'destination_delete') AND a.status_code = 404)) IS NOT FALSE
), mailbox AS (
    SELECT DISTINCT ON (a.domain, a.local_part) a.type, a.domain, a.local_part, a.forward_to, a.enabled, a.only_forwards, a.succeeded, a.created_at
      FROM attempt AS a
     WHERE (a.type)::text IN ('rule', 'rule_delete')
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), inbox AS (
    SELECT DISTINCT ON (a.forward_to) a.type, a.forward_to, a.succeeded,
           (SELECT d.cloudflare_id FROM attempt AS d
             WHERE (d.type)::text = 'destination' AND (d.forward_to)::text = (a.forward_to)::text AND d.cloudflare_id IS NOT NULL
             ORDER BY d.created_at DESC, d.id LIMIT 1) AS address_id
      FROM attempt AS a
     WHERE (a.type)::text IN ('destination', 'destination_delete')
     ORDER BY a.forward_to, a.created_at DESC, a.id
), rule AS (
    SELECT DISTINCT ON (a.domain, a.local_part) a.domain, a.local_part, a.cloudflare_id AS rule_id
      FROM attempt AS a
     WHERE (a.type)::text = 'rule' AND a.cloudflare_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM attempt AS d
                        WHERE (d.type)::text = 'rule_delete' AND d.succeeded
                          AND (d.domain)::text = (a.domain)::text AND (d.local_part)::text = (a.local_part)::text AND d.created_at > a.created_at)
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), keep AS (
    SELECT DISTINCT ON (a.domain, a.local_part) a.type, a.domain, a.local_part, a.forward_to, a.succeeded, a.updated_at
      FROM attempt AS a
     WHERE (a.type)::text IN ('forward', 'forward_delete')
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), worker AS (
    SELECT NULLIF(current_setting('app.script', true), '') AS version,
           EXISTS (SELECT 1 FROM tried AS s WHERE (s.type)::text = 'script' AND s.status_code BETWEEN 200 AND 299) AS ready
), todo AS (
    SELECT false AS redo, 'destination'::character varying(20) AS type, d.domain, NULL::character varying(64) AS local_part, d.forward_to,
           NULL::boolean AS enabled, ((d.name)::text || ' 的本人信箱')::character varying(200) AS note, d.changed_at AS created_at
      FROM (SELECT DISTINCT ON (p.forward_to) p.*
              FROM person AS p
             WHERE p.ended IS NULL
               AND NOT EXISTS (SELECT 1 FROM inbox AS i WHERE (i.forward_to)::text = (p.forward_to)::text AND (i.type)::text = 'destination')
               AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'destination' AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
             ORDER BY p.forward_to, p.changed_at) AS d
    UNION ALL
    SELECT false, 'rule', p.domain, p.local_part, p.forward_to, true, p.label, p.changed_at
      FROM person AS p
      LEFT JOIN keep AS k ON (k.type)::text = 'forward' AND k.succeeded AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part AND (k.forward_to)::text = (p.forward_to)::text
     WHERE p.ended IS NULL
       AND NOT EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND (m.forward_to)::text = (p.forward_to)::text AND m.enabled
                          AND (m.succeeded IS NOT TRUE OR k.domain IS NULL OR NOT m.only_forwards))
       AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'rule' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND (a.forward_to)::text = (p.forward_to)::text AND a.enabled
                          AND (k.domain IS NULL OR NOT a.only_forwards)
                          AND a.created_at >= GREATEST(p.retry_at, COALESCE(k.updated_at, '-infinity'::timestamp with time zone)))
    UNION ALL
    SELECT false, 'rule', d.domain, d.local_part, d.rule_to, false, (d.label || '（停用）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.domain, p.local_part) p.*, m.forward_to AS rule_to
              FROM person AS p
              JOIN mailbox AS m ON (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND m.enabled AND m.succeeded
             WHERE p.state = 'suspended'
               AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.ended IS NULL AND q.domain = p.domain AND q.local_part = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'rule' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND NOT a.enabled AND a.created_at >= p.retry_at)
             ORDER BY p.domain, p.local_part, p.changed_at DESC) AS d
    UNION ALL
    SELECT false, 'rule_delete', d.domain, d.local_part, d.rule_to, NULL, (d.label || '（刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.domain, p.local_part) p.*, m.forward_to AS rule_to
              FROM person AS p
              JOIN mailbox AS m ON (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND m.succeeded
             WHERE p.state = 'deleted'
               AND EXISTS (SELECT 1 FROM rule AS r WHERE (r.domain)::text = p.domain AND (r.local_part)::text = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.state IS DISTINCT FROM 'deleted' AND q.domain = p.domain AND q.local_part = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'rule_delete' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND a.created_at >= p.retry_at)
             ORDER BY p.domain, p.local_part, p.changed_at DESC) AS d
    UNION ALL
    SELECT false, 'destination_delete', d.domain, NULL, d.forward_to, NULL, ((d.name)::text || ' 的本人信箱（刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.forward_to) p.*
              FROM person AS p
             WHERE p.state = 'deleted' AND p.kind = 'person'
               AND EXISTS (SELECT 1 FROM inbox AS i WHERE (i.forward_to)::text = (p.forward_to)::text AND (i.type)::text = 'destination' AND i.succeeded AND i.address_id IS NOT NULL)
               AND NOT EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.forward_to)::text = (p.forward_to)::text AND ((m.type)::text = 'rule' OR m.succeeded IS NOT TRUE))
               AND NOT EXISTS (SELECT 1 FROM people AS u WHERE (u.forward_to)::text = (p.forward_to)::text AND u.state IS DISTINCT FROM 'deleted')
               AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'destination_delete' AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
             ORDER BY p.forward_to, p.changed_at DESC) AS d
    UNION ALL
    SELECT false, 'script', (SELECT min(p.domain) FROM person AS p WHERE p.kind = 'person' AND p.ended IS NULL), NULL, NULL, NULL, w.version, to_timestamp(0)
      FROM worker AS w
     WHERE w.version IS NOT NULL
       AND EXISTS (SELECT 1 FROM person AS p WHERE p.kind = 'person' AND p.ended IS NULL)
       AND NOT EXISTS (SELECT 1 FROM tried AS s WHERE (s.type)::text = 'script' AND (s.note)::text = w.version AND (s.status_code BETWEEN 200 AND 299) IS NOT FALSE)
       AND NOT EXISTS (SELECT 1 FROM tried AS s
                        WHERE (s.type)::text = 'script' AND (s.note)::text = w.version
                          AND s.created_at >= GREATEST(COALESCE((SELECT max(c.changed_at) FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare'), '-infinity'::timestamp with time zone),
                                                       now() - LEAST(GREATEST((SELECT max(f.created_at) - min(f.created_at) FROM tried AS f
                                                                                WHERE (f.type)::text = 'script' AND (f.note)::text = w.version), interval '10 minutes'),
                                                                     interval '1 day')))
    UNION ALL
    SELECT false, 'forward', p.domain, p.local_part, p.forward_to, NULL, (p.label || '（收信對照）'), p.changed_at
      FROM person AS p
     WHERE p.kind = 'person' AND p.ended IS NULL
       AND (SELECT w.ready FROM worker AS w)
       AND NOT EXISTS (SELECT 1 FROM keep AS k WHERE (k.type)::text = 'forward' AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part AND (k.forward_to)::text = (p.forward_to)::text)
       AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'forward' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
    UNION ALL
    SELECT false, 'forward_delete', d.domain, d.local_part, d.keep_to, NULL, (d.label || '（收信對照刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.domain, p.local_part) p.*, k.forward_to AS keep_to
              FROM person AS p
              JOIN keep AS k ON (k.type)::text = 'forward' AND k.succeeded AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part
             WHERE p.state = 'deleted' AND p.kind = 'person'
               AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.state IS DISTINCT FROM 'deleted' AND q.domain = p.domain AND q.local_part = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM tried AS a WHERE (a.type)::text = 'forward_delete' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND a.created_at >= p.retry_at)
             ORDER BY p.domain, p.local_part, p.changed_at DESC) AS d
    UNION ALL
    SELECT true, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.domain, a.local_part) a.*
              FROM tried AS a
             WHERE (a.type)::text IN ('rule', 'rule_delete')
             ORDER BY a.domain, a.local_part, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL
    UNION ALL
    SELECT true, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.forward_to) a.*
              FROM tried AS a
             WHERE (a.type)::text IN ('destination', 'destination_delete')
             ORDER BY a.forward_to, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL
    UNION ALL
    SELECT true, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.domain, a.local_part) a.*
              FROM tried AS a
             WHERE (a.type)::text IN ('forward', 'forward_delete')
             ORDER BY a.domain, a.local_part, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL
    UNION ALL
    SELECT true, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT a.*
              FROM tried AS a
             WHERE (a.type)::text = 'script'
             ORDER BY a.created_at DESC, a.id
             LIMIT 1) AS l
     WHERE l.status_code IS NULL
), due AS (
    SELECT t.*,
           (CASE WHEN (t.type)::text IN ('rule', 'rule_delete') THEN 'rule:' || t.local_part || '@' || t.domain
                 WHEN (t.type)::text IN ('forward', 'forward_delete') THEN 'forward:' || t.local_part || '@' || t.domain
                 WHEN (t.type)::text = 'script' THEN 'script'
                 ELSE 'destination:' || t.forward_to END)::character varying(330) AS code
      FROM todo AS t
), work AS (
SELECT t.redo, t.code, COALESCE(p.attempt, 0) + 1 AS attempt, t.type, t.domain::character varying(253) AS domain, t.local_part, t.forward_to, t.enabled, t.note,
       CASE (t.type)::text
            WHEN 'destination' THEN jsonb_build_object('email', t.forward_to)
            WHEN 'rule' THEN jsonb_build_object(
                     'name', t.local_part || '@' || t.domain,
                     'enabled', t.enabled,
                     'matchers', jsonb_build_array(jsonb_build_object('type', 'literal', 'field', 'to', 'value', t.local_part || '@' || t.domain)),
                     'actions', jsonb_build_array(CASE WHEN k.domain IS NULL THEN jsonb_build_object('type', 'forward', 'value', jsonb_build_array(t.forward_to))
                                                       ELSE jsonb_build_object('type', 'worker', 'value', jsonb_build_array('kunigo-mail')) END))
            WHEN 'script' THEN jsonb_build_object(
                     'main_module', 'worker.js',
                     'compatibility_date', '2026-12-01',
                     'bindings', jsonb_build_array(jsonb_build_object('type', 'kv_namespace', 'name', 'MAIL', 'namespace_id', '{namespace}')))
            WHEN 'forward' THEN jsonb_build_array(jsonb_build_object('key', 'forward/' || lower(t.local_part || '@' || t.domain), 'value', t.forward_to))
            WHEN 'forward_delete' THEN jsonb_build_array('forward/' || lower(t.local_part || '@' || t.domain))
       END AS payload,
       CASE (t.type)::text
            WHEN 'destination' THEN '/accounts/{account}/email/routing/addresses'
            WHEN 'destination_delete' THEN '/accounts/{account}/email/routing/addresses/' || i.address_id
            WHEN 'script' THEN '/accounts/{account}/workers/scripts/kunigo-mail'
            WHEN 'forward' THEN '/accounts/{account}/storage/kv/namespaces/{namespace}/bulk'
            WHEN 'forward_delete' THEN '/accounts/{account}/storage/kv/namespaces/{namespace}/bulk/delete'
            ELSE '/zones/{zone}/email/routing/rules' || COALESCE('/' || r.rule_id, '')
       END AS path,
       (CASE WHEN (t.type)::text IN ('rule_delete', 'destination_delete') THEN 'DELETE'
             WHEN (t.type)::text = 'rule' AND r.rule_id IS NOT NULL THEN 'PUT'
             WHEN (t.type)::text IN ('script', 'forward') THEN 'PUT'
             ELSE 'POST' END)::character varying(6) AS method,
       t.created_at,
       (row_number() OVER (ORDER BY t.created_at, t.type))::integer AS position
  FROM due AS t
  LEFT JOIN LATERAL (SELECT q.attempt, q.is_running FROM tried AS q WHERE (q.code)::text = (t.code)::text ORDER BY q.attempt DESC LIMIT 1) AS p ON true
  LEFT JOIN rule AS r ON (t.type)::text IN ('rule', 'rule_delete') AND r.domain::text = t.domain::text AND r.local_part::text = t.local_part::text
  LEFT JOIN inbox AS i ON (t.type)::text = 'destination_delete' AND (i.forward_to)::text = (t.forward_to)::text
  LEFT JOIN keep AS k ON (t.type)::text = 'rule' AND (k.type)::text = 'forward' AND k.succeeded AND k.domain::text = t.domain::text AND k.local_part::text = t.local_part::text AND (k.forward_to)::text = (t.forward_to)::text
 WHERE p.is_running IS NOT TRUE
)
SELECT 'todo'::character varying(20) AS type, NULL::uuid AS id, NULL::uuid AS box_id, NULL::character varying(320) AS email,
       w.domain, (w.local_part)::character varying(64) AS local_part, NULL::character varying(63) AS sub, NULL::character varying(253) AS zone,
       (w.forward_to)::character varying(255) AS forward_to, w.enabled, (w.note)::character varying(200) AS note,
       NULL::character varying(40) AS employee_no, NULL::character varying(100) AS name,
       NULL::character varying(20) AS state, NULL::character varying(20) AS state_name, NULL::character varying(600) AS state_text, NULL::character varying(500) AS reason,
       NULL::character varying(40) AS actor_no, NULL::character varying(100) AS changed_by,
       (w.type)::character varying(20) AS action, w.payload, w.path, w.method,
       NULL::integer AS account_id, w.position, w.created_at, NULL::text AS created_text, NULL::text AS changed_text,
       w.code, w.attempt, now() + interval '3 minutes' AS expires_at, w.redo
  FROM work AS w
UNION ALL
SELECT 'mailbox', v.id, v.id, ((v.local_part)::text || '@' || (v.domain)::text), v.domain, v.local_part,
       split_part((v.domain)::text, '.', 1), substr((v.domain)::text, strpos((v.domain)::text, '.') + 1),
       NULL, NULL, v.note, v.employee_no, v.name,
       v.state,
       CASE v.state WHEN 'live' THEN '收信中' WHEN 'refused' THEN 'Cloudflare 未接受' ELSE '建立中' END,
       CASE v.state WHEN 'live' THEN '收信中' WHEN 'refused' THEN 'Cloudflare 未接受：' || v.reason ELSE '建立中' END,
       v.reason, v.actor_no,
       (SELECT a.name FROM people AS a WHERE (a.employee_no)::text = (v.actor_no)::text LIMIT 1),
       NULL, NULL, NULL, NULL, NULL, v.seat, v.created_at,
       to_char(v.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
       to_char(v.updated_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
       NULL, NULL, NULL, NULL
  FROM (SELECT l.*, (row_number() OVER (ORDER BY l.created_at DESC, l.id))::integer AS seat FROM live AS l) AS v
UNION ALL
SELECT 'removed', b.removed_id, b.id, ((b.local_part)::text || '@' || (b.domain)::text), b.domain, b.local_part, NULL, NULL,
       NULL, NULL, b.note, b.employee_no, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, b.removed_at, NULL, NULL,
       NULL, NULL, NULL, NULL
  FROM box AS b
 WHERE b.removed_id IS NOT NULL
UNION ALL
SELECT 'person', NULL, NULL, o.email, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, o.employee_no, o.name, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, o.seat, o.ready_at, NULL, NULL,
       NULL, NULL, NULL, NULL
  FROM (SELECT w.*, (row_number() OVER (ORDER BY w.name, w.employee_no))::integer AS seat FROM owner AS w) AS o
UNION ALL
SELECT 'inbox', NULL, NULL, i.email, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, i.account_id, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL
  FROM (SELECT DISTINCT ON (lower((p.email)::text))
       (lower((p.email)::text))::character varying(320) AS email,
       p.id AS account_id
  FROM people AS p
 WHERE p.email IS NOT NULL AND p.id IS NOT NULL AND p.state IS DISTINCT FROM 'deleted'
   AND (SELECT (a.type)::text = 'forward' AND a.status_code BETWEEN 200 AND 299
          FROM tried AS a
         WHERE (a.type)::text IN ('forward', 'forward_delete')
           AND lower((a.local_part)::text || '@' || (a.domain)::text) = lower((p.email)::text)
           AND (a.status_code BETWEEN 200 AND 299) IS NOT FALSE
         ORDER BY a.created_at DESC, a.id
         LIMIT 1)
 ORDER BY lower((p.email)::text), (p.state = 'ready') DESC, p.ready_at DESC NULLS LAST) AS i;

COMMENT ON VIEW address.vw_address IS '信箱位址主題，以 type 區分。todo：公司信箱和註冊用信箱轉寄、公司信箱收信要交給 Cloudflare 的每一筆：辦好的人登記本人信箱、建轉寄；停用的人停收；刪除的人刪規則、本人信箱沒人用就刪；停收、刪規則時 Cloudflare 沒做成的，隔 10 分鐘起再試，間隔跟著拉長、最多 1 天，到做成為止；開著的註冊用信箱建轉寄、刪掉的刪規則；收信程式放上去、每個辦好的人的對照記上去、規則交給收信程式；開始了、過了時限還沒有結果的再送一次。 mailbox、removed、person：註冊用信箱的畫面要的每一列：現在有的註冊用信箱和 Cloudflare 那邊做到哪（mailbox）、刪掉的（removed）、能拿註冊用信箱的人（person）。 inbox：信會進 WebMail 的每一個公司信箱和它是誰的：沒刪除的人員，公司信箱的對照記在 Workers KV；Kunigo.EdgeJob 照它把從 Cloudflare 拿回來的信寫進那個人的收件匣。';

COMMENT ON COLUMN address.vw_address.type IS 'todo＝要交給 Cloudflare 的一筆，Kunigo.EdgeJob 照 position 的先後送；mailbox＝現在有的註冊用信箱；removed＝刪掉的註冊用信箱，剛刪掉的能復原；person＝能拿註冊用信箱的人（辦好、有本人信箱的人員）；inbox＝信會進 WebMail 的一個公司信箱和它是誰的。';
COMMENT ON COLUMN address.vw_address.id IS '[mailbox] 開這個註冊用信箱的那一列；[removed] 刪除的那一列，把它刪掉就是復原。';
COMMENT ON COLUMN address.vw_address.box_id IS '[mailbox][removed] 開這個註冊用信箱的那一列。';
COMMENT ON COLUMN address.vw_address.email IS '[mailbox][removed] 這個註冊用信箱；[person] 他的公司信箱；[inbox] 公司信箱，全小寫。';
COMMENT ON COLUMN address.vw_address.domain IS '[todo] 網域；Kunigo.EdgeJob 用它向 Cloudflare 查 zone 與帳號。 [mailbox][removed] 註冊用信箱的網域：子網域加主網域。';
COMMENT ON COLUMN address.vw_address.local_part IS '[todo] 照 action 分：[rule][rule_delete][forward][forward_delete] @ 前面那一段。 [mailbox][removed] 信箱名稱：@ 前面那一段。';
COMMENT ON COLUMN address.vw_address.sub IS '[mailbox] 子網域：網域的第一段。';
COMMENT ON COLUMN address.vw_address.zone IS '[mailbox] 網域：子網域後面那一段。';
COMMENT ON COLUMN address.vw_address.forward_to IS '[todo] 照 action 分：[rule][rule_delete] 收到的信轉給哪個信箱；[destination][destination_delete] 本人信箱；[forward][forward_delete] 公司信箱對到的本人信箱。';
COMMENT ON COLUMN address.vw_address.enabled IS '[todo] 照 action 分：[rule] 收不收信：建轉寄是 true，停收是 false。';
COMMENT ON COLUMN address.vw_address.note IS '[todo] 備註：這個公司信箱、註冊用信箱給誰用；[script] 收信程式的版本。 [mailbox][removed] 用途。';
COMMENT ON COLUMN address.vw_address.employee_no IS '[mailbox][removed] 使用人：人員的 AD；[person] 這個人的 AD。';
COMMENT ON COLUMN address.vw_address.name IS '[mailbox] 使用人的姓名；[person] 這個人的姓名。';
COMMENT ON COLUMN address.vw_address.state IS '[mailbox] new＝建立中（還沒交給 Cloudflare，或 Cloudflare 還沒回）；live＝收信中；refused＝Cloudflare 沒收下。';
COMMENT ON COLUMN address.vw_address.state_name IS '[mailbox] 狀態，畫面上顯示的字：建立中、收信中、Cloudflare 未接受。';
COMMENT ON COLUMN address.vw_address.state_text IS '[mailbox] 狀態；Cloudflare 未接受時後面接它回的原因。';
COMMENT ON COLUMN address.vw_address.reason IS '[mailbox] Cloudflare 沒收下時它回的原因；其餘是空的。';
COMMENT ON COLUMN address.vw_address.actor_no IS '[mailbox] 最後修改人員：人員的 AD。';
COMMENT ON COLUMN address.vw_address.changed_by IS '[mailbox] 最後修改人員的姓名。';
COMMENT ON COLUMN address.vw_address.action IS '[todo] 要做的是哪一種，寫回 address 時就是 start 那一列的 action：rule＝轉寄規則（建、停收、改成交給收信程式）；rule_delete＝刪掉轉寄規則；destination＝登記轉寄目的地（本人信箱）；destination_delete＝刪掉轉寄目的地；script＝放上收信程式；forward＝記上公司信箱對到哪個本人信箱；forward_delete＝刪掉那一筆對照。';
COMMENT ON COLUMN address.vw_address.payload IS '[todo] 照 action 分：送去 Cloudflare 的內容：[rule] 轉寄規則的 name、enabled、matchers、actions（對照記好的交給收信程式，其他的轉寄）；[destination] email；[script] 收信程式的設定（主檔、相容日期、綁上的 Workers KV），程式本身由 Kunigo.EdgeJob 附上；[forward] 一筆鍵和值；[forward_delete] 一個鍵；刪規則、刪目的地沒有內容。';
COMMENT ON COLUMN address.vw_address.path IS '[todo] 照 action 分：接在 Cloudflare API（/client/v4）後面那一段：[rule][rule_delete] /zones/{zone}/email/routing/rules，Cloudflare 上有規則再接 /規則識別碼；[destination] /accounts/{account}/email/routing/addresses；[destination_delete] 再接 /目的地識別碼；[script] /accounts/{account}/workers/scripts/kunigo-mail；[forward] /accounts/{account}/storage/kv/namespaces/{namespace}/bulk；[forward_delete] 再接 /delete。';
COMMENT ON COLUMN address.vw_address.method IS '[todo] 照 action 分：送去 Cloudflare 的 HTTP 方法：[rule] Cloudflare 上有規則是 PUT，沒有是 POST；[destination] POST；[rule_delete][destination_delete] DELETE；[script][forward] PUT；[forward_delete] POST。';
COMMENT ON COLUMN address.vw_address.account_id IS '[inbox] 這個公司信箱是誰的：帳號編號（principal 的 id）。';
COMMENT ON COLUMN address.vw_address.position IS '[todo] 交給 Cloudflare 的先後，由 1 起：照 created_at，同一時刻照 action。[mailbox] 在畫面上排第幾個，新開的在前。[person] 在選單排第幾個，照姓名。';
COMMENT ON COLUMN address.vw_address.created_at IS '[todo] 那個人辦好或停用、刪除的時刻；再送一次的是上一次開始的時刻。 [mailbox] 開的時刻；[removed] 刪掉的時刻；[person] 辦好的時刻。';
COMMENT ON COLUMN address.vw_address.created_text IS '[mailbox] 建立時間，公司設定的時區，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN address.vw_address.changed_text IS '[mailbox] 最後修改時間，公司設定的時區，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN address.vw_address.code IS '[todo] 是 Cloudflare 上的哪一樣東西，寫回 address 時就是 start、result 的 code；同一樣東西有一次還在做就不列。';
COMMENT ON COLUMN address.vw_address.attempt IS '[todo] 這一樣東西這一次是第幾次。';
COMMENT ON COLUMN address.vw_address.expires_at IS '[todo] 這一次開始的話，時限到什麼時候。';
COMMENT ON COLUMN address.vw_address.redo IS '[todo] 上一次開始了沒有結果，可能已經做成：要建的先看 Cloudflare 上有沒有那一筆，有就不再建。';

GRANT SELECT ON address.vw_address TO kunigo, edgejob;

-- 公司信箱轉寄和收信：要交給 Cloudflare 的每一筆，一筆一列，照 created_at、type 的先後送（同一個人先登記本人信箱、再建轉寄規則）
--   還沒寫過的（id 是空的）：Kunigo.EdgeJob 先寫一筆，再送，Cloudflare 的回覆寫回那一筆
--     destination         辦好的人：本人信箱登記為轉寄目的地（這個本人信箱現在沒有登記著、也沒有正在送的一筆）
--     rule                辦好的人：公司信箱轉寄到本人信箱（這個公司信箱現在不是轉到本人信箱的開著的規則；Cloudflare 在本人點驗證信之前拒收）
--     rule（停收）         停用的人：公司信箱停收（這個公司信箱現在是建成功的開著的規則）
--     rule_delete         刪除的人：公司信箱的規則從 Cloudflare 刪掉（這個公司信箱現在在 Cloudflare 上有規則）
--     destination_delete  刪除的人：本人信箱從 Cloudflare 的轉寄目的地刪掉（沒有任何規則轉到它、沒有別的沒刪除的人用它；Cloudflare 刪目的地時會把轉到它的規則全部關掉，所以有規則在用就不刪）
--     停收、刪除：同一個公司信箱已經有辦好的人在用（刪掉後重新申請）就不做
--     送過失敗的：辦好的人之後登入成功過、或服務設定的 Cloudflare 之後改過，才再列出
--     script              收信程式（Email Worker kunigo-mail，收到的信存一份在 Workers KV、同時轉到本人信箱）：讀這支 view 的程式帶的那一版（連線設定 app.script）還沒放上去就列出，Kunigo.EdgeJob 把它帶的程式放上去；沒帶版本的程式讀不到這一列
--                         送過失敗的：隔一段時間再列出，第一次隔 10 分鐘，之後每次隔的時間是「這一版第一次送到上一次送」那麼久，最長一天；服務設定的 Cloudflare 改過就馬上列出
--     forward             辦好的人、收信程式放上去之後：公司信箱對到哪個本人信箱，記到 Workers KV 給收信程式讀（鍵 forward/公司信箱）
--     rule（交給收信程式）  對照記好的人：轉寄規則的動作從轉寄改成交給收信程式；對照還沒記好的、註冊用信箱，動作是轉寄
--     forward_delete      刪除的人：對照從 Workers KV 刪掉（同一個公司信箱已經有辦好的人在用就不做）
--   寫過、還沒有 Cloudflare 回覆的（id 有值）：送到一半停了的，再送一次
--   註冊用信箱（address 的 mailbox、mailbox_delete）當成一個人來算：公司信箱是那個註冊用信箱，本人信箱是拿到它的人的本人信箱
--     開著、拿到它的人還是辦好的：建轉寄規則；刪掉滿 10 秒（10 秒內可以復原）、或拿到它的人停用、刪除了：刪規則
--     送過失敗的：隔一段時間再列出（在 Cloudflare 把子網域加好、本人點了驗證信之後自己會好）；第一次隔 10 分鐘，之後每次隔的時間是「開或刪到上一次送」那麼久，最長一天
-- path 接在 https://api.cloudflare.com/client/v4 後面；{zone}、{account} 由 Kunigo.EdgeJob 用網域查到的 zone 填上，{namespace} 填上名字是 kunigo-mail 的 Workers KV 的識別碼。
CREATE VIEW address.vw_address WITH (security_invoker = true) AS
WITH box AS (
    -- 開過的每一個註冊用信箱，和它之後第一筆刪除的時刻
    SELECT m.domain, m.local_part, m.employee_no, m.created_at,
           (SELECT min(d.created_at) FROM address.address AS d
             WHERE (d.type)::text = 'mailbox_delete' AND (d.domain)::text = (m.domain)::text AND (d.local_part)::text = (m.local_part)::text AND d.created_at >= m.created_at) AS removed_at
      FROM address.address AS m
     WHERE (m.type)::text = 'mailbox'
), person AS (
    SELECT 'person'::text AS kind, p.employee_no, p.name, ((p.name)::text || ' 的公司信箱') AS label, (p.email)::text AS email, p.forward_to, p.state,
           split_part((p.email)::text, '@', 1) AS local_part,
           split_part((p.email)::text, '@', 2) AS domain,
           CASE p.state WHEN 'suspended' THEN '停用' WHEN 'deleted' THEN '刪除' END AS ended,
           COALESCE(p.deleted_at, p.suspended_at, p.ready_at, p.created_at) AS changed_at,
           -- 送過失敗的，這個時刻之後才再列出：本人最近一次登入成功、服務設定的 Cloudflare 最近一次改過、這個人辦好或停用刪除的時刻，取最晚的
           GREATEST(COALESCE((SELECT max(a.first_at) FROM access_key.vw_access AS a
                               WHERE (a.type)::text IN ('login', 'ticket') AND (a.step)::text = 'done' AND (a.employee_no)::text = (p.employee_no)::text),
                             '-infinity'::timestamp with time zone),
                    COALESCE((SELECT max(c.updated_at) FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare'),
                             '-infinity'::timestamp with time zone),
                    COALESCE(p.deleted_at, p.suspended_at, p.ready_at, p.created_at)) AS retry_at
      FROM principal.vw_principal AS p
     WHERE (p.type)::text = 'user' AND p.english_name IS NOT NULL AND p.email IS NOT NULL AND p.forward_to IS NOT NULL
       AND p.state IN ('ready', 'suspended', 'deleted')
    UNION ALL
    SELECT 'mailbox', o.employee_no, o.name, ((o.name)::text || ' 的註冊用信箱'), ((b.local_part)::text || '@' || (b.domain)::text), o.forward_to, s.state,
           (b.local_part)::text, (b.domain)::text,
           CASE s.state WHEN 'deleted' THEN '刪除' END,
           s.changed_at,
           -- 送過失敗的，這個時刻之後才再列出：服務設定的 Cloudflare 最近一次改過、這個註冊用信箱開或刪的時刻、上一次送之後要隔的時間（10 分鐘到一天），取最晚的
           GREATEST(COALESCE((SELECT max(c.updated_at) FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare'),
                             '-infinity'::timestamp with time zone),
                    s.changed_at,
                    now() - LEAST(GREATEST(COALESCE((SELECT max(a.created_at) FROM address.address AS a
                                                      WHERE (a.type)::text IN ('rule', 'rule_delete') AND (a.domain)::text = (b.domain)::text AND (a.local_part)::text = (b.local_part)::text
                                                        AND a.created_at >= s.changed_at) - s.changed_at, interval '10 minutes'),
                                           interval '10 minutes'),
                                  interval '1 day'))
      FROM box AS b
      JOIN principal.vw_principal AS o ON (o.type)::text = 'user' AND (o.employee_no)::text = (b.employee_no)::text AND o.forward_to IS NOT NULL
     CROSS JOIN LATERAL (SELECT k.state,
                                CASE k.state WHEN 'ready' THEN b.created_at
                                     ELSE GREATEST(b.created_at, COALESCE(b.removed_at, o.deleted_at, o.suspended_at, b.created_at)) END AS changed_at
                           FROM (SELECT CASE WHEN o.state = 'ready' AND (b.removed_at IS NULL OR b.removed_at > now() - interval '10 seconds')
                                             THEN 'ready' ELSE 'deleted' END AS state) AS k) AS s
), attempt AS (
    -- 送去 Cloudflare 的每一筆：成功（2xx）或還沒有回覆（正在送）的算數，回失敗的不算；刪除回 404（Cloudflare 上已經不在）算成功
    SELECT a.id, a.type, a.domain, a.local_part, a.forward_to, a.enabled, a.created_at, a.updated_at,
           a.response -> 'result' ->> 'id' AS cloudflare_id,
           (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text IN ('rule_delete', 'destination_delete') AND a.status_code = 404)) AS succeeded
      FROM address.address AS a
     WHERE (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text IN ('rule_delete', 'destination_delete') AND a.status_code = 404)) IS NOT FALSE
), mailbox AS (
    -- 每一個公司信箱現在的樣子：算數的最新一筆（type 是 rule 就是規則在，轉到哪、開著還是停收；rule_delete 就是刪掉了；succeeded 是 Cloudflare 回成功了沒）
    SELECT DISTINCT ON (a.domain, a.local_part) a.type, a.domain, a.local_part, a.forward_to, a.enabled, a.succeeded, a.created_at
      FROM attempt AS a
     WHERE (a.type)::text IN ('rule', 'rule_delete')
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), inbox AS (
    -- 每一個本人信箱現在的樣子：算數的最新一筆（destination 就是登記著，destination_delete 就是刪掉了）和登記時 Cloudflare 給的識別碼
    SELECT DISTINCT ON (a.forward_to) a.type, a.forward_to, a.succeeded,
           (SELECT d.cloudflare_id FROM attempt AS d
             WHERE (d.type)::text = 'destination' AND (d.forward_to)::text = (a.forward_to)::text AND d.cloudflare_id IS NOT NULL
             ORDER BY d.created_at DESC, d.id LIMIT 1) AS address_id
      FROM attempt AS a
     WHERE (a.type)::text IN ('destination', 'destination_delete')
     ORDER BY a.forward_to, a.created_at DESC, a.id
), rule AS (
    -- 每一個公司信箱在 Cloudflare 上的規則識別碼：最後一次刪成功之後建的最新一筆；有就改它（PUT）、刪它（DELETE），沒有就新建（POST）
    SELECT DISTINCT ON (a.domain, a.local_part) a.domain, a.local_part, a.cloudflare_id AS rule_id
      FROM attempt AS a
     WHERE (a.type)::text = 'rule' AND a.cloudflare_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM attempt AS d
                        WHERE (d.type)::text = 'rule_delete' AND d.succeeded
                          AND (d.domain)::text = (a.domain)::text AND (d.local_part)::text = (a.local_part)::text AND d.created_at > a.created_at)
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), keep AS (
    -- 每一個公司信箱記在 Workers KV 的對照現在的樣子：算數的最新一筆（forward 就是記著對到哪個本人信箱，forward_delete 就是刪掉了）；updated_at 是 Cloudflare 回覆寫回來的時刻
    SELECT DISTINCT ON (a.domain, a.local_part) a.type, a.domain, a.local_part, a.forward_to, a.succeeded, a.updated_at
      FROM attempt AS a
     WHERE (a.type)::text IN ('forward', 'forward_delete')
     ORDER BY a.domain, a.local_part, a.created_at DESC, a.id
), worker AS (
    -- 收信程式：version 是讀這支 view 的程式帶的那一版（沒帶是空的）；ready 是放上 Cloudflare 成功過（哪一版都算）
    SELECT NULLIF(current_setting('app.script', true), '') AS version,
           EXISTS (SELECT 1 FROM address.address AS s WHERE (s.type)::text = 'script' AND s.status_code BETWEEN 200 AND 299) AS ready
), todo AS (
    SELECT NULL::uuid AS id, 'destination'::character varying(20) AS type, d.domain, NULL::character varying(64) AS local_part, d.forward_to,
           NULL::boolean AS enabled, ((d.name)::text || ' 的本人信箱')::character varying(200) AS note, d.changed_at AS created_at
      FROM (SELECT DISTINCT ON (p.forward_to) p.*
              FROM person AS p
             WHERE p.ended IS NULL
               AND NOT EXISTS (SELECT 1 FROM inbox AS i WHERE (i.forward_to)::text = (p.forward_to)::text AND (i.type)::text = 'destination')
               AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'destination' AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
             -- 同一個本人信箱只登記一次（一個人和他的註冊用信箱用同一個本人信箱）
             ORDER BY p.forward_to, p.changed_at) AS d
    UNION ALL
    SELECT NULL, 'rule', p.domain, p.local_part, p.forward_to, true, p.label, p.changed_at
      FROM person AS p
      -- 對照記好了：規則要交給收信程式；還沒記好：規則轉寄。對照記好（k.updated_at）之後才寫的那一筆規則，送的就是交給收信程式；之前寫的是轉寄
      LEFT JOIN keep AS k ON (k.type)::text = 'forward' AND k.succeeded AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part AND (k.forward_to)::text = (p.forward_to)::text
     WHERE p.ended IS NULL
       AND NOT EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND (m.forward_to)::text = (p.forward_to)::text AND m.enabled
                          AND (m.succeeded IS NOT TRUE OR k.domain IS NULL OR m.created_at >= k.updated_at))
       -- 對照記好之後還沒送過的，送一次把動作換成交給收信程式
       AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'rule' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND (a.forward_to)::text = (p.forward_to)::text AND a.enabled
                          AND a.created_at >= GREATEST(p.retry_at, COALESCE(k.updated_at, '-infinity'::timestamp with time zone)))
    UNION ALL
    SELECT NULL, 'rule', p.domain, p.local_part, p.forward_to, false, (p.label || '（停用）'), p.changed_at
      FROM person AS p
     WHERE p.state = 'suspended'
       AND EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND (m.forward_to)::text = (p.forward_to)::text AND m.enabled AND m.succeeded)
       -- 同一個公司信箱已經有辦好的人在用：不停收
       AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.ended IS NULL AND q.domain = p.domain AND q.local_part = p.local_part)
       AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'rule' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND NOT a.enabled AND a.created_at >= p.retry_at)
    UNION ALL
    SELECT NULL, 'rule_delete', d.domain, d.local_part, d.forward_to, NULL, (d.label || '（刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.domain, p.local_part) p.*
              FROM person AS p
             WHERE p.state = 'deleted'
               AND EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.type)::text = 'rule' AND (m.domain)::text = p.domain AND (m.local_part)::text = p.local_part AND (m.forward_to)::text = (p.forward_to)::text AND m.succeeded)
               AND EXISTS (SELECT 1 FROM rule AS r WHERE (r.domain)::text = p.domain AND (r.local_part)::text = p.local_part)
               -- 同一個公司信箱已經有辦好的人在用：不刪
               AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.ended IS NULL AND q.domain = p.domain AND q.local_part = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'rule_delete' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND a.created_at >= p.retry_at)
             ORDER BY p.domain, p.local_part, p.changed_at DESC) AS d
    UNION ALL
    SELECT NULL, 'destination_delete', d.domain, NULL, d.forward_to, NULL, ((d.name)::text || ' 的本人信箱（刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.forward_to) p.*
              FROM person AS p
             WHERE p.state = 'deleted' AND p.kind = 'person'
               AND EXISTS (SELECT 1 FROM inbox AS i WHERE (i.forward_to)::text = (p.forward_to)::text AND (i.type)::text = 'destination' AND i.succeeded AND i.address_id IS NOT NULL)
               -- 還有規則轉到它（連正在刪、還沒回覆的也算）就不刪
               AND NOT EXISTS (SELECT 1 FROM mailbox AS m WHERE (m.forward_to)::text = (p.forward_to)::text AND ((m.type)::text = 'rule' OR m.succeeded IS NOT TRUE))
               -- 還有沒刪除的人用它當本人信箱就不刪
               AND NOT EXISTS (SELECT 1 FROM principal.vw_principal AS u WHERE (u.type)::text = 'user' AND (u.forward_to)::text = (p.forward_to)::text AND u.state IS DISTINCT FROM 'deleted')
               AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'destination_delete' AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
             ORDER BY p.forward_to, p.changed_at DESC) AS d
    UNION ALL
    -- 收信程式：有辦好的人，這一版還沒放成功、也沒有正在送的一筆
    SELECT NULL, 'script', (SELECT min(p.domain) FROM person AS p WHERE p.kind = 'person' AND p.ended IS NULL), NULL, NULL, NULL, w.version, to_timestamp(0)
      FROM worker AS w
     WHERE w.version IS NOT NULL
       AND EXISTS (SELECT 1 FROM person AS p WHERE p.kind = 'person' AND p.ended IS NULL)
       AND NOT EXISTS (SELECT 1 FROM address.address AS s WHERE (s.type)::text = 'script' AND (s.note)::text = w.version AND (s.status_code BETWEEN 200 AND 299) IS NOT FALSE)
       AND NOT EXISTS (SELECT 1 FROM address.address AS s
                        WHERE (s.type)::text = 'script' AND (s.note)::text = w.version
                          AND s.created_at >= GREATEST(COALESCE((SELECT max(c.updated_at) FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare'), '-infinity'::timestamp with time zone),
                                                       now() - LEAST(GREATEST((SELECT max(f.created_at) - min(f.created_at) FROM address.address AS f
                                                                                WHERE (f.type)::text = 'script' AND (f.note)::text = w.version), interval '10 minutes'),
                                                                     interval '1 day')))
    UNION ALL
    -- 對照：辦好的人、收信程式放上去之後，這個公司信箱還沒記著對到他的本人信箱
    SELECT NULL, 'forward', p.domain, p.local_part, p.forward_to, NULL, (p.label || '（收信對照）'), p.changed_at
      FROM person AS p
     WHERE p.kind = 'person' AND p.ended IS NULL
       AND (SELECT w.ready FROM worker AS w)
       AND NOT EXISTS (SELECT 1 FROM keep AS k WHERE (k.type)::text = 'forward' AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part AND (k.forward_to)::text = (p.forward_to)::text)
       AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'forward' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND (a.forward_to)::text = (p.forward_to)::text AND a.created_at >= p.retry_at)
    UNION ALL
    SELECT NULL, 'forward_delete', d.domain, d.local_part, d.forward_to, NULL, (d.label || '（收信對照刪除）'), d.changed_at
      FROM (SELECT DISTINCT ON (p.domain, p.local_part) p.*
              FROM person AS p
             WHERE p.state = 'deleted' AND p.kind = 'person'
               AND EXISTS (SELECT 1 FROM keep AS k WHERE (k.type)::text = 'forward' AND k.succeeded AND (k.domain)::text = p.domain AND (k.local_part)::text = p.local_part AND (k.forward_to)::text = (p.forward_to)::text)
               -- 同一個公司信箱已經有辦好的人在用：不刪
               AND NOT EXISTS (SELECT 1 FROM person AS q WHERE q.ended IS NULL AND q.domain = p.domain AND q.local_part = p.local_part)
               AND NOT EXISTS (SELECT 1 FROM address.address AS a WHERE (a.type)::text = 'forward_delete' AND (a.domain)::text = p.domain AND (a.local_part)::text = p.local_part AND a.created_at >= p.retry_at)
             ORDER BY p.domain, p.local_part, p.changed_at DESC) AS d
    UNION ALL
    -- 寫過、還沒有回覆的：轉寄規則看每一個公司信箱最新的那一筆，轉寄目的地看每一個本人信箱最新的那一筆，對照看每一個公司信箱最新的那一筆，收信程式看最新的那一筆
    SELECT l.id, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.domain, a.local_part) a.*
              FROM address.address AS a
             WHERE (a.type)::text IN ('rule', 'rule_delete')
             ORDER BY a.domain, a.local_part, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL AND l.response IS NULL
    UNION ALL
    SELECT l.id, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.forward_to) a.*
              FROM address.address AS a
             WHERE (a.type)::text IN ('destination', 'destination_delete')
             ORDER BY a.forward_to, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL AND l.response IS NULL
    UNION ALL
    SELECT l.id, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT DISTINCT ON (a.domain, a.local_part) a.*
              FROM address.address AS a
             WHERE (a.type)::text IN ('forward', 'forward_delete')
             ORDER BY a.domain, a.local_part, a.created_at DESC, a.id) AS l
     WHERE l.status_code IS NULL AND l.response IS NULL
    UNION ALL
    SELECT l.id, l.type, l.domain, l.local_part, l.forward_to, l.enabled, l.note, l.created_at
      FROM (SELECT a.*
              FROM address.address AS a
             WHERE (a.type)::text = 'script'
             ORDER BY a.created_at DESC, a.id
             LIMIT 1) AS l
     WHERE l.status_code IS NULL AND l.response IS NULL
)
SELECT t.id, t.type, t.domain::character varying(253) AS domain, t.local_part, t.forward_to, t.enabled, t.note,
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
       t.created_at
  FROM todo AS t
  LEFT JOIN rule AS r ON (t.type)::text IN ('rule', 'rule_delete') AND r.domain::text = t.domain::text AND r.local_part::text = t.local_part::text
  LEFT JOIN inbox AS i ON (t.type)::text = 'destination_delete' AND (i.forward_to)::text = (t.forward_to)::text
  LEFT JOIN keep AS k ON (t.type)::text = 'rule' AND (k.type)::text = 'forward' AND k.succeeded AND k.domain::text = t.domain::text AND k.local_part::text = t.local_part::text AND (k.forward_to)::text = (t.forward_to)::text;

COMMENT ON VIEW address.vw_address IS '公司信箱和註冊用信箱轉寄、公司信箱收信要交給 Cloudflare 的每一筆：辦好的人登記本人信箱、建轉寄；停用的人停收；刪除的人刪規則、本人信箱沒人用就刪；開著的註冊用信箱建轉寄、刪掉的刪規則；收信程式放上去、每個辦好的人的對照記上去、規則交給收信程式；寫過還沒有回覆的再送一次。';
COMMENT ON COLUMN address.vw_address.id IS '寫過的那一筆；空的是還沒寫過，Kunigo.EdgeJob 先寫一筆再送。Cloudflare 的回覆寫回這一筆。';
COMMENT ON COLUMN address.vw_address.type IS 'rule＝轉寄規則（建、停收、改成交給收信程式）；rule_delete＝刪掉轉寄規則；destination＝登記轉寄目的地（本人信箱）；destination_delete＝刪掉轉寄目的地；script＝放上收信程式；forward＝記上公司信箱對到哪個本人信箱；forward_delete＝刪掉那一筆對照。';
COMMENT ON COLUMN address.vw_address.domain IS '網域；Kunigo.EdgeJob 用它向 Cloudflare 查 zone 與帳號。';
COMMENT ON COLUMN address.vw_address.local_part IS '[rule][rule_delete][forward][forward_delete] @ 前面那一段。';
COMMENT ON COLUMN address.vw_address.forward_to IS '[rule][rule_delete] 收到的信轉給哪個信箱；[destination][destination_delete] 本人信箱；[forward][forward_delete] 公司信箱對到的本人信箱。';
COMMENT ON COLUMN address.vw_address.enabled IS '[rule] 收不收信：建轉寄是 true，停收是 false。';
COMMENT ON COLUMN address.vw_address.note IS '備註：這個公司信箱、註冊用信箱給誰用；[script] 收信程式的版本。';
COMMENT ON COLUMN address.vw_address.payload IS '送去 Cloudflare 的內容：[rule] 轉寄規則的 name、enabled、matchers、actions（對照記好的交給收信程式，其他的轉寄）；[destination] email；[script] 收信程式的設定（主檔、相容日期、綁上的 Workers KV），程式本身由 Kunigo.EdgeJob 附上；[forward] 一筆鍵和值；[forward_delete] 一個鍵；刪規則、刪目的地沒有內容。';
COMMENT ON COLUMN address.vw_address.path IS '接在 Cloudflare API（/client/v4）後面那一段：[rule][rule_delete] /zones/{zone}/email/routing/rules，Cloudflare 上有規則再接 /規則識別碼；[destination] /accounts/{account}/email/routing/addresses；[destination_delete] 再接 /目的地識別碼；[script] /accounts/{account}/workers/scripts/kunigo-mail；[forward] /accounts/{account}/storage/kv/namespaces/{namespace}/bulk；[forward_delete] 再接 /delete。';
COMMENT ON COLUMN address.vw_address.method IS '送去 Cloudflare 的 HTTP 方法：[rule] Cloudflare 上有規則是 PUT，沒有是 POST；[destination] POST；[rule_delete][destination_delete] DELETE；[script][forward] PUT；[forward_delete] POST。';
COMMENT ON COLUMN address.vw_address.created_at IS '[寫過的] 寫進來的時刻；[還沒寫過的] 那個人辦好或停用、刪除的時刻。照它的先後送。';

GRANT SELECT ON address.vw_address TO kunigo;

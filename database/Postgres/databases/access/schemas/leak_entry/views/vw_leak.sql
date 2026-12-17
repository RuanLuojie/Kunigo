-- 外洩檢查：每一組要盯的密碼一列（target），每一位要收外洩提醒的人一列（notice）
--   target  同一個 source、source_id 一列：現在盯的是最新那一列 watch；刪掉了（unwatch 在最新 watch 之後）或人已停用、刪除就不列
--           count 是最近一次寫下的次數（查到一樣的不重寫）；checked_at 是開始盯之後最近一輪查完（scan）的時刻；due＝今天（台北時間）還沒查過；leaked_at＝現在這組密碼最早被知道外洩的時刻（查到出現過，或本人按了「不是我」）
--   notice  這次查到次數比上一次多、還沒排信的那幾次，同一個人同一個 source 合成一封；source 對到範本 source || '_breach'，沒有範本的 source 不寄（例 login 改由換新密碼處理）
CREATE VIEW leak_entry.vw_leak WITH (security_invoker = true) AS
WITH ended AS (
    SELECT unnest(e.parent_nos) AS employee_no
      FROM principal.principal AS e
     WHERE (e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])
), watch AS (
    SELECT DISTINCT ON (w.source, w.source_id) w.id, w.source, w.source_id, w.owner_no, w.sealed, w.key_version, w.created_at
      FROM leak_entry.leak_entry AS w
     WHERE (w.type)::text = 'watch'::text
     ORDER BY w.source, w.source_id, w.created_at DESC, w.id DESC
), report AS (
    SELECT r.source, r.source_id, r.owner_no, r.created_at
      FROM leak_entry.leak_entry AS r
     WHERE (r.type)::text = 'report'::text
), checked AS (
    SELECT c.id, c.watch_id, c.count, c.mail_id, c.created_at,
           coalesce(lag(c.count) OVER (PARTITION BY c.watch_id ORDER BY c.created_at, c.id), 0) AS was
      FROM leak_entry.leak_entry AS c
     WHERE (c.type)::text = 'check'::text
), target AS (
    SELECT t.source, t.source_id, t.owner_no
      FROM (SELECT source, source_id, owner_no FROM watch
            UNION
            SELECT source, source_id, owner_no FROM report) AS t
     WHERE NOT EXISTS (SELECT 1 FROM ended AS x WHERE x.employee_no = (t.owner_no)::text)
       AND NOT EXISTS (SELECT 1 FROM leak_entry.leak_entry AS u
                        JOIN watch AS w ON (w.source)::text = (u.source)::text AND w.source_id = u.source_id
                       WHERE (u.type)::text = 'unwatch'::text AND (u.source)::text = (t.source)::text AND u.source_id = t.source_id AND u.created_at >= w.created_at)
), now_day AS (
    SELECT (now() AT TIME ZONE 'Asia/Taipei')::date AS today
)
SELECT 'target'::character varying(20) AS type,
    w.id,
    t.source, t.source_id, t.owner_no,
    w.sealed, w.key_version,
    l.count,
    s.checked_at,
    (w.id IS NOT NULL AND (s.checked_at IS NULL OR (s.checked_at AT TIME ZONE 'Asia/Taipei')::date < d.today)) AS due,
    LEAST(
        (SELECT min(c.created_at) FROM checked AS c WHERE c.watch_id = w.id AND c.count > 0),
        (SELECT min(r.created_at) FROM report AS r
          WHERE (r.source)::text = (t.source)::text AND r.source_id = t.source_id AND r.created_at >= coalesce(w.created_at, '-infinity'::timestamp with time zone))
    ) AS leaked_at,
    NULL::integer[] AS check_ids,
    NULL::jsonb AS mail,
    w.created_at
   FROM target AS t
     LEFT JOIN watch AS w ON (w.source)::text = (t.source)::text AND w.source_id = t.source_id
     LEFT JOIN LATERAL (SELECT c.count FROM checked AS c WHERE c.watch_id = w.id ORDER BY c.created_at DESC, c.id DESC LIMIT 1) AS l ON true
     LEFT JOIN LATERAL (SELECT max(x.created_at) AS checked_at FROM leak_entry.leak_entry AS x
                         WHERE (x.type)::text = 'scan'::text AND x.created_at >= w.created_at) AS s ON true
     CROSS JOIN now_day AS d
UNION ALL
SELECT 'notice'::character varying(20),
    NULL::integer,
    t.source, NULL::integer, t.owner_no,
    NULL::bytea, NULL::integer,
    count(DISTINCT c.watch_id)::integer,
    max(c.created_at),
    NULL::boolean,
    NULL::timestamp with time zone,
    array_agg(c.id ORDER BY c.id),
    jsonb_build_object('sender', m.sender, 'recipients', jsonb_build_array(p.email), 'subject', m.title, 'template_id', m.template_id,
                       'template_variables', jsonb_build_object('name', access_key.html((p.name)::text), 'count', (count(DISTINCT c.watch_id))::text)),
    min(c.created_at)
   FROM target AS t
     JOIN watch AS w ON (w.source)::text = (t.source)::text AND w.source_id = t.source_id
     JOIN checked AS c ON c.watch_id = w.id AND c.count > c.was AND c.mail_id IS NULL
     JOIN principal.principal AS p ON (p.type)::text = 'user'::text AND (p.employee_no)::text = (t.owner_no)::text
     JOIN message_template.vw_mail_template AS m ON (m.code)::text = ((t.source)::text || '_breach'::text) AND m.template_id IS NOT NULL
  GROUP BY t.source, t.owner_no, p.email, p.name, m.sender, m.title, m.template_id;

COMMENT ON VIEW leak_entry.vw_leak IS '外洩檢查：target＝每一組現在要盯的密碼（出現幾次、今天查過沒、最早什麼時候外洩）；notice＝每一位要收外洩提醒的人（同一個人同一個功能合成一封）。n8n 照 due 查、照 notice 排信；vw_account 照 login 的 leaked_at 換新密碼；kunigo_one 的 vw_vault 照 vault 的 count 顯示。';

COMMENT ON COLUMN leak_entry.vw_leak.type IS 'target＝一組要盯的密碼；notice＝一封要排的外洩提醒。';

COMMENT ON COLUMN leak_entry.vw_leak.id IS '[target] 現在盯的那一列 watch 的 id；還沒寫 watch、只有回報的是空的。';

COMMENT ON COLUMN leak_entry.vw_leak.source IS '密碼存在哪個功能（例 vault、login）。';

COMMENT ON COLUMN leak_entry.vw_leak.source_id IS '[target] 那個功能裡的哪一筆。';

COMMENT ON COLUMN leak_entry.vw_leak.owner_no IS '密碼是誰的：人員的 AD。';

COMMENT ON COLUMN leak_entry.vw_leak.sealed IS '[target] 鎖住的密碼指紋，n8n 用私鑰解開。';

COMMENT ON COLUMN leak_entry.vw_leak.key_version IS '[target] sealed 用第幾版的鑰匙鎖的。';

COMMENT ON COLUMN leak_entry.vw_leak.count IS '[target] 最近一次查到出現幾次，還沒查過是空的；[notice] 這次要通知的有幾組。';

COMMENT ON COLUMN leak_entry.vw_leak.checked_at IS '[target] 開始盯之後最近一輪查完的時刻（scan），還沒查過是空的；[notice] 這幾次裡最晚查到的時刻。';

COMMENT ON COLUMN leak_entry.vw_leak.due IS '[target] 今天（台北時間）還沒查過、要查。';

COMMENT ON COLUMN leak_entry.vw_leak.leaked_at IS '[target] 現在這組密碼最早被知道外洩的時刻：查到出現過，或本人在這組開始盯之後按了「不是我」；沒有是空的。';

COMMENT ON COLUMN leak_entry.vw_leak.check_ids IS '[notice] 這封信涵蓋的那幾列 check，排信後把信的 id 寫回它們的 mail_id。';

COMMENT ON COLUMN leak_entry.vw_leak.mail IS '[notice] 要寫進 mail 的那封信：sender、recipients（公司信箱）、subject、template_id、template_variables（name、count）。';

COMMENT ON COLUMN leak_entry.vw_leak.created_at IS '[target] 開始盯的時刻；[notice] 這幾次裡最早查的時刻。';

GRANT SELECT ON leak_entry.vw_leak TO kunigo;

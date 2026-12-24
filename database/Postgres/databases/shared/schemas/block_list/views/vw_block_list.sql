-- 黑名單：一個對象一列看它最新的那一次（還擋著的、到期或解除的）
CREATE VIEW block_list.vw_block_list WITH (security_invoker = true) AS
WITH people AS MATERIALIZED (
    SELECT p.employee_no, p.name FROM principal.vw_principal AS p WHERE (p.type)::text = 'user'
), every AS (
    SELECT b.*,
           (b.expires_at IS NOT NULL AND b.expires_at <= b.created_at) AS lift,
           row_number() OVER (PARTITION BY b.type, b.value ORDER BY b.id DESC) AS nth,
           min(b.id) OVER (PARTITION BY b.type, b.value) AS first_id,
           lag(b.id) OVER (PARTITION BY b.type, b.value ORDER BY b.id) AS before_id,
           lag(b.expires_at) OVER (PARTITION BY b.type, b.value ORDER BY b.id) AS before_until
      FROM block_list.block_list AS b
), counted AS (
    SELECT c.block_id, sum(c.amount) AS amount, max(c.updated_at) AS last_at FROM detection_count.vw_detection_count AS c WHERE (c.type)::text = 'blocked' GROUP BY c.block_id
), last AS (
    SELECT * FROM every WHERE nth = 1
), shown AS (
    SELECT DISTINCT ON (e.type, e.value) e.*
      FROM every AS e
     WHERE NOT e.lift
     ORDER BY e.type, e.value, e.id DESC
), began AS (
    SELECT e.type, e.value, max(e.created_at) AS blocked_at, max(e.id) AS start_id
      FROM every AS e
     WHERE NOT e.lift AND (e.before_id IS NULL OR (e.before_until IS NOT NULL AND e.before_until <= e.created_at))
     GROUP BY e.type, e.value
), listed AS (
SELECT l.first_id AS id,
       l.id AS last_id,
       (CASE WHEN l.expires_at IS NULL OR l.expires_at > now() THEN 'blocked' ELSE 'ended' END)::character varying(10) AS state,
       (l.lift AND public.can_undo(l.created_at)) AS can_restore,
       l.type,
       (COALESCE((SELECT k.name FROM block_list.kind(l.type) AS k), l.type) || CASE WHEN s.new_device_only THEN '，只限沒登入過的裝置' ELSE '' END)::character varying(40) AS type_text,
       l.value,
       concat_ws(' ', l.value, (SELECT u.name FROM people AS u WHERE (l.type)::text = 'account' AND (u.employee_no)::text = l.value LIMIT 1)) AS value_text,
       s.reason,
       s.new_device_only,
       COALESCE(n.amount, 0) AS blocked_count,
       n.last_at,
       s.rule_id,
       s.blocked_by,
       s.expires_at,
       COALESCE(to_char(s.expires_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD"T"HH24:MI'), '')::character varying(16) AS expires_wall,
       COALESCE(to_char(s.expires_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), '永久')::character varying(16) AS expires_text,
       (CASE WHEN l.lift THEN l.created_at END) AS lifted_at,
       g.blocked_at,
       to_char(g.blocked_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI')::character varying(16) AS created_text,
       l.account_id,
       l.created_at AS updated_at
  FROM last AS l
  JOIN shown AS s ON s.type = l.type AND s.value = l.value
  JOIN began AS g ON g.type = l.type AND g.value = l.value
  LEFT JOIN LATERAL (SELECT sum(c.amount) AS amount, max(c.last_at) AS last_at FROM every AS e JOIN counted AS c ON c.block_id = e.id WHERE e.type = l.type AND e.value = l.value AND e.id >= g.start_id) AS n ON true
)
SELECT l.id, l.last_id, l.state, l.can_restore, l.type, l.type_text, l.value, l.value_text, l.reason, l.rule_id, l.blocked_by, l.expires_at, l.expires_wall, l.expires_text,
       ((SELECT firewall.places()) ->> (l.id)::text)::text AS place_text, l.lifted_at, l.blocked_at, l.created_text, l.account_id, l.updated_at,
       COALESCE((extract(epoch FROM l.expires_at) * 1000000)::bigint, 9223372036854775807) AS "position",
       (SELECT jsonb_object_agg(p.employee_no, p.name) FROM people AS p) ->> event_log.changed_no('block', (l.id)::text) AS changed_by, event_log.changed_text('block', (l.id)::text) AS changed_text,
       l.new_device_only, l.blocked_count,
       CASE WHEN l.blocked_count > 0 THEN to_char(l.blocked_count, 'FM999,999,999,990') || ' 次，最後一次 ' || to_char(l.last_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') ELSE '0 次' END AS count_text
  FROM listed AS l;

COMMENT ON VIEW block_list.vw_block_list IS '黑名單主題。一個對象一列（type 是擋的種類）：擋的是什麼、為什麼、擋到什麼時候、現在擋不擋、還能不能復原，「黑名單」頁讀；還擋著的是 state = blocked，登入時照它看帳號、信箱、信箱的網域擋不擋。';

COMMENT ON COLUMN block_list.vw_block_list.id IS '這個對象第一列的編號；之後延長、解除、復原都還是這一個。';

COMMENT ON COLUMN block_list.vw_block_list.last_id IS '這個對象最新一列的編號：剛寫的那一列照它找到這一筆。';

COMMENT ON COLUMN block_list.vw_block_list.state IS 'blocked＝還擋著；ended＝已經到期或解除。';

COMMENT ON COLUMN block_list.vw_block_list.can_restore IS '剛解除，還能復原：畫面上寫 10 秒，多留 5 秒。';

COMMENT ON COLUMN block_list.vw_block_list.reason IS '封鎖原因：偵測規則的名稱；人工新增的是「手動」。';

COMMENT ON COLUMN block_list.vw_block_list.rule_id IS '照哪一條規則擋的；人工擋的是空的。';

COMMENT ON COLUMN block_list.vw_block_list.blocked_by IS '誰擋的：人員的 AD；照規則擋的是空的。';

COMMENT ON COLUMN block_list.vw_block_list.expires_at IS '擋到什麼時候；空的是永久；解除了的是被解除前寫的時刻。';

COMMENT ON COLUMN block_list.vw_block_list.place_text IS '封鎖位置：Kunigo、Cloudflare，還是只有 Kunigo；到期、解除的是空的。';

COMMENT ON COLUMN block_list.vw_block_list.lifted_at IS '解除的時刻；最新一列不是解除的是空的。';

COMMENT ON COLUMN block_list.vw_block_list.blocked_at IS '這一次從什麼時候開始擋。';

COMMENT ON COLUMN block_list.vw_block_list.updated_at IS '最新一列寫下的時刻（例如擋、延長、解除）。';

COMMENT ON COLUMN block_list.vw_block_list.type IS '擋的是哪一種，同 block_list.type。';

COMMENT ON COLUMN block_list.vw_block_list.type_text IS '種類在畫面上的字；只擋沒登入過的裝置的，後面寫出來。';

COMMENT ON COLUMN block_list.vw_block_list.value IS '擋的值。';

COMMENT ON COLUMN block_list.vw_block_list.value_text IS '擋的值在畫面上的字：帳號後面加姓名，其他就是那個值。';

COMMENT ON COLUMN block_list.vw_block_list.expires_wall IS '擋到什麼時候，公司設定的時區，日期時間欄位要的格式（2026-12-16T14:30）；永久的是空字串。';

COMMENT ON COLUMN block_list.vw_block_list.expires_text IS '擋到什麼時候，公司設定的時區，畫面上的字（2026-12-16 14:30）；永久的寫「永久」。';

COMMENT ON COLUMN block_list.vw_block_list.created_text IS '這一次從什麼時候開始擋，公司設定的時區，畫面上的字。';

COMMENT ON COLUMN block_list.vw_block_list.account_id IS '看得到這一列的帳號編號；空的是每個人都看得到。';

COMMENT ON COLUMN block_list.vw_block_list."position" IS '在畫面上的先後，快到期的在前，永久的在最後。';

COMMENT ON COLUMN block_list.vw_block_list.changed_by IS '最後修改人員：最新的那一筆紀錄是誰做的；沒有紀錄是空的。';
COMMENT ON COLUMN block_list.vw_block_list.changed_text IS '最後修改時間：最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN block_list.vw_block_list.new_device_only IS '只擋沒登入過的裝置。';
COMMENT ON COLUMN block_list.vw_block_list.blocked_count IS '這一次開始擋之後，又送來、被擋下幾次。';
COMMENT ON COLUMN block_list.vw_block_list.count_text IS '被擋下幾次和最後一次的時間，公司設定的時區，畫面上的字；還沒有的寫「0 次」。';

GRANT SELECT ON block_list.vw_block_list TO kunigo, edgejob, mailjob;

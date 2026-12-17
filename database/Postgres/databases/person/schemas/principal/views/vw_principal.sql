-- 每一個主體一列（組織、角色、人員，和辦好、發設定連結、換新密碼、停用、刪除這些事件列、紀錄列），算出目前的狀態，和畫面上要列的字
-- 狀態只從事件列算，不另存：刪除 > 停用 > 辦好 > 建立；信寄得怎樣不算人員的狀態
-- 組織的上下層（tree）：每一個組織在第幾層、從最上層一路到它的 AD（照它排就是一層一層往下排）
CREATE VIEW principal.vw_principal WITH (security_invoker = true) AS
WITH RECURSIVE tree AS (
    SELECT o.employee_no, 0 AS level, (o.employee_no)::text AS path
      FROM principal.principal AS o
     WHERE (o.type)::text = 'organization' AND cardinality(o.parent_nos) = 0
    UNION ALL
    SELECT o.employee_no, t.level + 1, t.path || '/' || (o.employee_no)::text
      FROM principal.principal AS o
      JOIN tree AS t ON (t.employee_no)::text = o.parent_nos[1]
     WHERE (o.type)::text = 'organization' AND t.level < 20
)
SELECT p.id, p.type, p.employee_no, p.name, p.english_name, p.description, p.parent_nos, p.manager_nos,
       p.email, p.forward_to, p.domain, p.asset_codes, p.mail_id,
       s.state,
       e.ready_at, e.suspended_at, e.deleted_at, p.password_changed_at,
       CASE s.state WHEN 'created' THEN '建立' WHEN 'ready' THEN '辦好' WHEN 'suspended' THEN '停用' WHEN 'deleted' THEN '刪除' ELSE '啟用中' END AS state_name,
       k.role_no,
       (SELECT (r.name)::text FROM principal.principal AS r WHERE (r.employee_no)::text = k.role_no) AS role_name,
       k.other_role_nos,
       principal.names_of(k.other_role_nos) AS other_role_names,
       g.org_no,
       (SELECT (o.name)::text FROM principal.principal AS o WHERE (o.employee_no)::text = g.org_no) AS org_name,
       CASE WHEN (p.type)::text = 'organization' THEN principal.names_of(p.manager_nos) END AS manager_names,
       CASE WHEN k.listed THEN principal.asset_names(p.asset_codes) END AS asset_names,
       CASE WHEN k.listed THEN principal.barred_names(p.asset_codes) END AS barred_names,
       CASE WHEN (p.type)::text = 'organization' THEN
            (SELECT count(*) FROM principal.principal AS r
              WHERE (r.type)::text = 'role' AND r.parent_nos[1] = (p.employee_no)::text
                AND NOT EXISTS (SELECT 1 FROM principal.principal AS x WHERE (x.type)::text = 'delete' AND x.parent_nos @> ARRAY[(r.employee_no)::text]))::integer
       END AS role_count,
       CASE (p.type)::text
            WHEN 'role' THEN
            (SELECT count(*) FROM principal.principal AS u
              WHERE (u.type)::text = 'user' AND u.parent_nos @> ARRAY[(p.employee_no)::text]
                AND NOT EXISTS (SELECT 1 FROM principal.principal AS x WHERE (x.type)::text = 'delete' AND x.parent_nos @> ARRAY[(u.employee_no)::text]))::integer
            WHEN 'organization' THEN
            (SELECT count(*) FROM principal.principal AS u
               JOIN principal.principal AS r ON (r.employee_no)::text = u.parent_nos[1] AND (r.type)::text = 'role'
              WHERE (u.type)::text = 'user' AND r.parent_nos[1] = (p.employee_no)::text
                AND NOT EXISTS (SELECT 1 FROM principal.principal AS x WHERE (x.type)::text = 'delete' AND x.parent_nos @> ARRAY[(u.employee_no)::text]))::integer
       END AS user_count,
       CASE WHEN (p.type)::text = 'user' THEN
            (SELECT count(*) FROM access_key.vw_access AS a
              WHERE (a.type)::text = 'ticket' AND a.active AND (a.employee_no)::text = (p.employee_no)::text)::integer
       END AS device_count,
       u.setup_code,
       u.setup_expires_at,
       t.level,
       t.path,
       CASE WHEN k.listed THEN
            (SELECT (a.name)::text FROM principal.principal AS c
               LEFT JOIN principal.principal AS a ON (a.employee_no)::text = (c.actor_no)::text
              WHERE (c.type)::text = 'change' AND c.parent_nos @> ARRAY[(p.employee_no)::text]
              ORDER BY c.id DESC LIMIT 1)
       END AS changed_by,
       CASE WHEN k.listed THEN
            (SELECT to_char(c.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') FROM principal.principal AS c
              WHERE (c.type)::text = 'change' AND c.parent_nos @> ARRAY[(p.employee_no)::text]
              ORDER BY c.id DESC LIMIT 1)
       END AS changed_text,
       to_char(p.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') AS created_text,
       k.target_no,
       (w.type)::text AS target_type,
       (w.name)::text AS target_name,
       p.actor_no,
       (a.name)::text AS actor_name,
       p.detail ->> 'action' AS action,
       CASE p.detail ->> 'action' WHEN 'create' THEN '新增' WHEN 'update' THEN '修改' WHEN 'ready' THEN '辦好' WHEN 'join' THEN '發設定連結' WHEN 'password' THEN '更換密碼' WHEN 'suspend' THEN '停用' WHEN 'delete' THEN '刪除' WHEN 'restore' THEN '復原' END AS action_name,
       CASE WHEN (p.type)::text = 'change' THEN principal.describe_change(p.detail, (w.type)::text) END AS changes,
       p.account_id, p.created_at, p.updated_at
  FROM principal.principal AS p
  CROSS JOIN LATERAL (
        SELECT (p.type)::text IN ('user', 'role', 'organization') AS listed,
               CASE WHEN (p.type)::text = 'user' THEN p.parent_nos[1] END AS role_no,
               CASE WHEN (p.type)::text = 'user' THEN p.parent_nos[2:] END AS other_role_nos,
               CASE WHEN (p.type)::text NOT IN ('user', 'role', 'organization') THEN p.parent_nos[1] END AS target_no
       ) AS k
  LEFT JOIN LATERAL (
        SELECT max(x.created_at) FILTER (WHERE (x.type)::text = 'ready') AS ready_at,
               max(x.created_at) FILTER (WHERE (x.type)::text = 'suspend') AS suspended_at,
               max(x.created_at) FILTER (WHERE (x.type)::text = 'delete') AS deleted_at
          FROM principal.principal AS x
         WHERE k.listed AND x.parent_nos @> ARRAY[(p.employee_no)::text]
           AND (x.type)::text IN ('ready', 'suspend', 'delete')
       ) AS e ON true
  CROSS JOIN LATERAL (
        SELECT CASE
                   WHEN NOT k.listed THEN NULL
                   WHEN e.deleted_at IS NOT NULL THEN 'deleted'
                   WHEN e.suspended_at IS NOT NULL THEN 'suspended'
                   WHEN (p.type)::text <> 'user' THEN NULL
                   WHEN e.ready_at IS NOT NULL OR p.password_hash IS NOT NULL THEN 'ready'
                   ELSE 'created'
               END AS state
       ) AS s
  CROSS JOIN LATERAL (
        SELECT CASE (p.type)::text
                   WHEN 'user' THEN (SELECT r.parent_nos[1] FROM principal.principal AS r WHERE (r.employee_no)::text = k.role_no)
                   WHEN 'role' THEN p.parent_nos[1]
                   WHEN 'organization' THEN p.parent_nos[1]
               END AS org_no
       ) AS g
  LEFT JOIN LATERAL (
        SELECT (a.code)::text AS setup_code, a.expires_at AS setup_expires_at
          FROM access_key.vw_access AS a
         WHERE (p.type)::text = 'user' AND (a.type)::text = 'setup' AND a.active AND (a.employee_no)::text = (p.employee_no)::text
         ORDER BY a.expires_at DESC LIMIT 1
       ) AS u ON true
  LEFT JOIN tree AS t ON (p.type)::text = 'organization' AND (t.employee_no)::text = (p.employee_no)::text
  LEFT JOIN principal.principal AS w ON (w.employee_no)::text = k.target_no
  LEFT JOIN principal.principal AS a ON (p.type)::text = 'change' AND (a.employee_no)::text = (p.actor_no)::text;

COMMENT ON VIEW principal.vw_principal IS '每一個主體一列；人員、角色、組織多算出目前的狀態（state，只從辦好、停用、刪除這些事件列算出來）和畫面上要列的字；紀錄列（change）多算出誰做的、哪一筆、做了什麼。';
COMMENT ON COLUMN principal.vw_principal.state IS '[user] created＝建立（還沒辦好，不能登入）；ready＝辦好（設定連結發了，歡迎信排了；上線前就有密碼的人也算）；suspended＝停用；deleted＝刪除。[role][organization] suspended＝停用、deleted＝刪除，它給的功能不算；沒停用是空的。';
COMMENT ON COLUMN principal.vw_principal.setup_code IS '[user] 現在能用的設定連結上的權杖（還沒用過、沒過期）；沒有是空的。';
COMMENT ON COLUMN principal.vw_principal.setup_expires_at IS '[user] 那條設定連結的到期時刻。';
COMMENT ON COLUMN principal.vw_principal.ready_at IS '[user] 辦好的時間。';
COMMENT ON COLUMN principal.vw_principal.suspended_at IS '[user][role][organization] 停用的時間。';
COMMENT ON COLUMN principal.vw_principal.deleted_at IS '[user][role][organization] 刪除的時間。';
COMMENT ON COLUMN principal.vw_principal.mail_id IS '[ready][join][password] 這次排的信；[suspend][delete] 寄給本人的停用、刪除通知（mail 庫 mail.mail 的 id）。';
COMMENT ON COLUMN principal.vw_principal.state_name IS '[user] 建立、辦好、停用、刪除；[role][organization] 啟用中、停用、刪除。';
COMMENT ON COLUMN principal.vw_principal.role_no IS '[user] 主要角色（拿的第一個角色）的 AD。';
COMMENT ON COLUMN principal.vw_principal.role_name IS '[user] 主要角色的名稱。';
COMMENT ON COLUMN principal.vw_principal.other_role_nos IS '[user] 兼任的角色（第二個起）的 AD。';
COMMENT ON COLUMN principal.vw_principal.other_role_names IS '[user] 兼任的角色的名稱，用「、」接起來。';
COMMENT ON COLUMN principal.vw_principal.org_no IS '[user] 主要角色所屬組織的 AD，就是他的部門；[role] 所屬組織；[organization] 上層組織，最上層是空的。';
COMMENT ON COLUMN principal.vw_principal.org_name IS '[user][role][organization] org_no 那個組織的名稱。';
COMMENT ON COLUMN principal.vw_principal.manager_names IS '[organization] 負責人的名稱，用「、」接起來。';
COMMENT ON COLUMN principal.vw_principal.asset_names IS '[user][role][organization] 直接給它的功能的名稱，用「、」接起來。';
COMMENT ON COLUMN principal.vw_principal.barred_names IS '[role] 有畫面但不能按的按鈕，寫成「案件的給客戶」，用「、」接起來。';
COMMENT ON COLUMN principal.vw_principal.role_count IS '[organization] 直接屬於它、沒刪除的角色有幾個。';
COMMENT ON COLUMN principal.vw_principal.user_count IS '[role] 拿這個角色、沒刪除的人員有幾位；[organization] 主要角色在這個組織、沒刪除的人員有幾位。';
COMMENT ON COLUMN principal.vw_principal.device_count IS '[user] 現在登入著的裝置有幾台。';
COMMENT ON COLUMN principal.vw_principal.level IS '[organization] 在第幾層，最上層是 0。';
COMMENT ON COLUMN principal.vw_principal.path IS '[organization] 從最上層一路到它的 AD，用 / 接起來；照它排就是一層一層往下排。';
COMMENT ON COLUMN principal.vw_principal.changed_by IS '[user][role][organization] 最後一筆紀錄是誰做的（名稱）；直接在資料庫寫的是空的。';
COMMENT ON COLUMN principal.vw_principal.changed_text IS '[user][role][organization] 最後一筆紀錄的時間，台北時間，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN principal.vw_principal.created_text IS '建立時間，台北時間，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN principal.vw_principal.target_no IS '[change][ready][join][password][suspend][delete] 被做了事的那一筆的 AD。';
COMMENT ON COLUMN principal.vw_principal.target_type IS '[change][ready][join][password][suspend][delete] 那一筆是 user、role 還是 organization。';
COMMENT ON COLUMN principal.vw_principal.target_name IS '[change][ready][join][password][suspend][delete] 那一筆的名稱。';
COMMENT ON COLUMN principal.vw_principal.actor_name IS '[change] 做這件事的人的名稱；直接在資料庫寫的是空的。';
COMMENT ON COLUMN principal.vw_principal.action IS '[change] create、update、ready、join、password、suspend、delete、restore。';
COMMENT ON COLUMN principal.vw_principal.action_name IS '[change] 新增、修改、辦好、停用、刪除、復原。';
COMMENT ON COLUMN principal.vw_principal.changes IS '[change] 改了哪些欄位（JSON 陣列）：一個欄位一項，name 是欄位的名稱、from 是舊值、to 是新值；不是修改的是空陣列。';

GRANT SELECT ON principal.vw_principal TO kunigo;

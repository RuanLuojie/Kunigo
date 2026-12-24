-- 組織與人員：每一個組織、角色、人員一列，帶著目前的狀態和畫面上要列的字
CREATE VIEW principal.vw_principal WITH (security_invoker = true) AS
SELECT p.id, p.type, p.employee_no, p.name, p.english_name, p.description, p.parent_nos, p.manager_nos,
       p.email, p.forward_to, p.asset_codes, p.mail_id,
       s.state,
       e.ready_at, z.suspended_at, z.deleted_at,
       CASE s.state WHEN 'created' THEN '建立' WHEN 'ready' THEN '辦好' ELSE CASE WHEN k.listed THEN COALESCE(z.state_name, '啟用中') END END AS state_name,
       k.role_no,
       (SELECT (r.name)::text FROM principal.principal AS r WHERE (r.employee_no)::text = k.role_no) AS role_name,
       k.other_role_nos,
       principal.names_of(k.other_role_nos) AS other_role_names,
       g.org_no,
       (SELECT (o.name)::text FROM principal.principal AS o WHERE (o.employee_no)::text = g.org_no) AS org_name,
       CASE WHEN (p.type)::text = 'organization' THEN principal.names_of(p.manager_nos) END AS manager_names,
       CASE WHEN k.listed THEN asset_registry.asset_names(p.asset_codes) END AS asset_names,
       CASE WHEN k.listed THEN asset_registry.barred_names(p.asset_codes) END AS barred_names,
       CASE WHEN (p.type)::text = 'organization' THEN
            (SELECT count(*) FROM principal.principal AS r
              WHERE (r.type)::text = 'role' AND r.parent_nos[1] = (p.employee_no)::text
                AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.state = 'deleted' AND x.no = (r.employee_no)::text))::integer
       END AS role_count,
       CASE (p.type)::text
            WHEN 'role' THEN
            (SELECT count(*) FROM principal.principal AS u
              WHERE (u.type)::text = 'user' AND u.parent_nos @> ARRAY[(p.employee_no)::text]
                AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.state = 'deleted' AND x.no = (u.employee_no)::text))::integer
            WHEN 'organization' THEN
            (SELECT count(*) FROM principal.principal AS u
               JOIN principal.principal AS r ON (r.employee_no)::text = u.parent_nos[1] AND (r.type)::text = 'role'
              WHERE (u.type)::text = 'user' AND r.parent_nos[1] = (p.employee_no)::text
                AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.state = 'deleted' AND x.no = (u.employee_no)::text))::integer
       END AS user_count,
       CASE WHEN (p.type)::text = 'user' THEN
            (SELECT count(*) FROM access_key.vw_access_key AS a WHERE (a.type)::text = 'ticket' AND a.active AND (a.employee_no)::text = (p.employee_no)::text)::integer
       END AS device_count,
       CASE WHEN (p.type)::text = 'user' THEN (SELECT (a.code)::text FROM access_key.vw_access_key AS a WHERE (a.type)::text = 'setup' AND a.active AND (a.employee_no)::text = (p.employee_no)::text ORDER BY a.expires_at DESC LIMIT 1) END AS setup_code,
       CASE WHEN (p.type)::text = 'user' THEN (SELECT a.expires_at FROM access_key.vw_access_key AS a WHERE (a.type)::text = 'setup' AND a.active AND (a.employee_no)::text = (p.employee_no)::text ORDER BY a.expires_at DESC LIMIT 1) END AS setup_expires_at,
       t.level,
       t.path,
       to_char(p.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') AS created_text,
       p.account_id, p.created_at, p.updated_at,
       CASE WHEN (p.type)::text = 'organization' THEN
            (SELECT count(*) FROM principal.principal AS o
              WHERE (o.type)::text = 'organization' AND o.parent_nos[1] = (p.employee_no)::text
                AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.state = 'deleted' AND x.no = (o.employee_no)::text))::integer
       END AS child_count,
       z.stopped_id,
       public.can_undo(z.deleted_at) AS can_restore,
       CASE WHEN (p.type)::text = 'user' THEN (SELECT to_char(a.expires_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') FROM access_key.vw_access_key AS a WHERE (a.type)::text = 'setup' AND a.active AND (a.employee_no)::text = (p.employee_no)::text ORDER BY a.expires_at DESC LIMIT 1) END AS setup_until_text,
       CASE WHEN (p.type)::text = 'user' THEN (SELECT rtrim((SELECT b.site FROM brand.vw_brand AS b), '/') || '/setup?code=' || (a.code)::text FROM access_key.vw_access_key AS a WHERE (a.type)::text = 'setup' AND a.active AND (a.employee_no)::text = (p.employee_no)::text ORDER BY a.expires_at DESC LIMIT 1) END AS setup_link,
       CASE WHEN k.listed THEN (to_jsonb(p) - 'password_hash')::text END AS row_text,
       CASE WHEN (p.type)::text = 'user' AND (me.employee_no)::text = (p.employee_no)::text THEN 0
            WHEN (p.type)::text = 'role' AND s.state IS NULL THEN array_position(me.parent_nos, (p.employee_no)::text)
       END AS self_order,
       CASE (p.type)::text WHEN 'organization' THEN t.path WHEN 'user' THEN (p.employee_no)::text WHEN 'role' THEN (p.employee_no)::text WHEN 'stop' THEN (p.rule ->> 'state') || to_char(p.id, 'FM0000000000') END AS "position",
       CASE WHEN k.listed THEN (SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.principal AS u WHERE (u.type)::text = 'user') ->> event_log.changed_no((p.type)::text, (p.employee_no)::text) END AS changed_by,
       CASE WHEN k.listed THEN event_log.changed_text((p.type)::text, (p.employee_no)::text) END AS changed_text,
       p.code,
       (p.rule ->> 'icon')::character varying(40) AS icon,
       (p.rule ->> 'warn')::text AS warn
  FROM principal.principal AS p
  CROSS JOIN LATERAL (
        SELECT (p.type)::text IN ('user', 'role', 'organization') AS listed,
               CASE WHEN (p.type)::text = 'user' THEN p.parent_nos[1] END AS role_no,
               CASE WHEN (p.type)::text = 'user' THEN p.parent_nos[2:] END AS other_role_nos
       ) AS k
  LEFT JOIN LATERAL (
        SELECT m.employee_no, m.parent_nos
          FROM principal.principal AS m
         WHERE (m.type)::text = 'user' AND m.id = (NULLIF(current_setting('app.account_id', true), ''))::integer
           AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = (m.employee_no)::text)
       ) AS me ON k.listed
  LEFT JOIN LATERAL (
        SELECT max(x.created_at) FILTER (WHERE (x.type)::text = 'ready') AS ready_at,
               bool_or((x.type)::text = 'password_changed') AS has_password
          FROM principal.principal AS x
         WHERE k.listed AND x.parent_nos[1] = (p.employee_no)::text
           AND (x.type)::text IN ('ready', 'password_changed')
       ) AS e ON true
  LEFT JOIN LATERAL (
        SELECT max(x.created_at) FILTER (WHERE x.state = 'suspended') AS suspended_at,
               max(x.created_at) FILTER (WHERE x.state = 'deleted') AS deleted_at,
               max(x.id) AS stopped_id,
               (array_agg(x.state_name ORDER BY x.state, x.id DESC))[1] AS state_name
          FROM principal.stopped() AS x
         WHERE k.listed AND x.no = (p.employee_no)::text
       ) AS z ON true
  CROSS JOIN LATERAL (
        SELECT CASE
                   WHEN NOT k.listed THEN p.rule ->> 'state'
                   WHEN z.deleted_at IS NOT NULL THEN 'deleted'
                   WHEN z.suspended_at IS NOT NULL THEN 'suspended'
                   WHEN (p.type)::text <> 'user' THEN NULL
                   WHEN e.ready_at IS NOT NULL OR e.has_password THEN 'ready'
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
  LEFT JOIN (
        WITH RECURSIVE tree AS (
            SELECT (o.employee_no)::text AS employee_no, 0 AS level, (o.employee_no)::text AS path
              FROM principal.principal AS o
             WHERE (o.type)::text = 'organization' AND cardinality(o.parent_nos) = 0
            UNION ALL
            SELECT (o.employee_no)::text, t.level + 1, t.path || '/' || (o.employee_no)::text
              FROM principal.principal AS o
              JOIN tree AS t ON t.employee_no = o.parent_nos[1]
             WHERE (o.type)::text = 'organization' AND t.level < 20
        )
        SELECT tree.employee_no, tree.level, tree.path FROM tree) AS t ON (p.type)::text = 'organization' AND (t.employee_no)::text = (p.employee_no)::text;

COMMENT ON VIEW principal.vw_principal IS '每一個主體一列；人員、角色、組織多算出目前的狀態（state，只從辦好、設密碼、停用、刪除這些事件列算出來）和畫面上要列的字。';
COMMENT ON COLUMN principal.vw_principal.state IS '[user] created＝建立（還沒辦好，不能登入）；ready＝辦好（設定連結發了，歡迎信排了；設過密碼的人也算，換密碼的途中也是）；suspended＝停用；deleted＝刪除。[role][organization] suspended＝停用、deleted＝刪除，它給的功能不算；沒停用是空的。[stop] 這一種停用讓主體變成 suspended 還是 deleted。';
COMMENT ON COLUMN principal.vw_principal.setup_code IS '[user] 現在能用的設定連結上的權杖（還沒用過、沒過期）；沒有是空的。';
COMMENT ON COLUMN principal.vw_principal.setup_expires_at IS '[user] 那條設定連結的到期時刻。';
COMMENT ON COLUMN principal.vw_principal.ready_at IS '[user] 辦好的時間。';
COMMENT ON COLUMN principal.vw_principal.suspended_at IS '[user][role][organization] 停用的時間。';
COMMENT ON COLUMN principal.vw_principal.deleted_at IS '[user][role][organization] 刪除的時間。';
COMMENT ON COLUMN principal.vw_principal.mail_id IS '[ready][join][password] 這次排的信；[suspend][delete] 寄給本人的停用、刪除通知（mail.mail 的 id）。';
COMMENT ON COLUMN principal.vw_principal.state_name IS '[user] 建立、辦好，停用、刪除了的是那一種停用的名稱；[role][organization] 啟用中，停用、刪除了的是那一種停用的名稱。';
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
COMMENT ON COLUMN principal.vw_principal.created_text IS '建立時間，公司設定的時區，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN principal.vw_principal.child_count IS '[organization] 直接在它底下、沒刪除的子部門有幾個。';
COMMENT ON COLUMN principal.vw_principal.stopped_id IS '[user][role][organization] 最近一次停用、刪除的那一列事件的編號，刪掉它就是復原；沒有是空的。';
COMMENT ON COLUMN principal.vw_principal.can_restore IS '[user][role][organization] 最近一次刪除還在可以復原的時間內（public.can_undo）；沒刪除過是空的。';
COMMENT ON COLUMN principal.vw_principal.setup_until_text IS '[user] 那條設定連結的到期時間，公司設定的時區，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN principal.vw_principal.setup_link IS '[user] 那條設定連結的完整網址；沒有能用的是空的。';
COMMENT ON COLUMN principal.vw_principal.row_text IS '[user][role][organization] principal 表上的那一列（JSON，不含密碼的印鑑）；改一筆時從它整列帶過來。';
COMMENT ON COLUMN principal.vw_principal.self_order IS '[user][role] 外框的帳號列和角色用：登入的那一位（連線設定 app.account_id；停用、刪除的不算）自己那一列是 0，他持有、沒停用也沒刪除的角色照他的角色順序是 1、2、3…；其他列是空的。';

COMMENT ON COLUMN principal.vw_principal."position" IS '在畫面上的先後，小的在前：[user][role] 照 AD；[organization] 照上下層；[stop] 停用的在前、刪除的在後；[change] 新的在前。';

COMMENT ON COLUMN principal.vw_principal.changed_by IS '最後修改人員：最新的那一筆紀錄是誰做的；沒有紀錄是空的。';
COMMENT ON COLUMN principal.vw_principal.changed_text IS '最後修改時間：最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN principal.vw_principal.code IS '[stop] 這一種停用的代碼：停用、刪除一個主體的那一列，type 寫它。';
COMMENT ON COLUMN principal.vw_principal.icon IS '[stop] 按鈕的圖示。';
COMMENT ON COLUMN principal.vw_principal.warn IS '[stop] 按下去之前要看的字（JSON）：{人員 user、角色 role、部門 organization: 字}；沒寫的不用確認，做完可以復原。';

GRANT SELECT ON principal.vw_principal TO kunigo, mailjob, edgejob;

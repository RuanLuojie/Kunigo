-- 樣品確認讀的資料：讓樣品確認拿到現在的網址、版本、留言、確認
CREATE VIEW design.vw_design WITH (security_invoker = true) AS
WITH pass AS NOT MATERIALIZED (
     SELECT d.*
       FROM (SELECT o.id, o.type, o.request_id, o.key, o.created_at, CASE WHEN o.type <> 'link' THEN o.actor_no END AS actor_no
               FROM design.design o WHERE o.type IN ('link', 'pass', 'open') AND o.key IS NOT NULL) d
      WHERE CASE WHEN d.actor_no IS NULL THEN NOT EXISTS (SELECT 1 FROM design.design x WHERE x.request_id = d.request_id AND x.type IN ('link', 'stop') AND x.id > d.id)
                 ELSE d.created_at > now() - interval '1 day' END
), said AS (
     SELECT n.id, n.request_id, n.parent_id, n.actor_no, n.guest, n.created_at,
            COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (n.actor_no)::text), n.actor_no, n.name, '') AS who,
            to_char(n.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') AS at_text,
            COALESCE(e.body, n.body, '') AS body,
            e.body IS NOT NULL AS edited,
            (g.type IS NOT DISTINCT FROM 'drop' OR up.type IS NOT DISTINCT FROM 'drop') AS gone,
            h.file_ids, h.file_names, h.file_sizes, h.picture_ids, h.picture_names
       FROM design.design n
       LEFT JOIN LATERAL (SELECT q.body FROM design.design q WHERE q.type = 'edit' AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) e ON true
       LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
       LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.parent_id ORDER BY q.id DESC LIMIT 1) up ON true
       CROSS JOIN LATERAL (SELECT array_agg('note-' || h.id ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_names, array_agg(h.size ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_sizes,
                array_agg('note-' || h.id ORDER BY h.id) FILTER (WHERE h.picture) AS picture_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE h.picture) AS picture_names
           FROM (SELECT f.id, f.name::text AS name, CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END AS size, lower(f.name) ~ '\.(png|jpe?g|gif|webp)$' AS picture FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id) h) h
      WHERE n.type = 'reply'
)
 SELECT ('book')::character varying(20) AS type,
        (b.request_id)::character varying(64) AS id,
        (b.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (l.key)::character varying(64) AS key,
        (a.version)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (NULL)::character varying(64) AS author,
        (NULL)::character varying(40) AS actor_no,
        (a.name)::character varying(255) AS who,
        (to_char(a.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (NULL)::boolean AS edited,
        (NULL)::boolean AS gone,
        (NULL)::integer AS done,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (CASE WHEN o.times = 0 THEN '還沒看過' ELSE '看過 ' || o.times || ' 次，最後 ' || to_char(o.last_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || '；留言 ' || t.total || ' 則，' || t.still || ' 則待修改' END)::text AS look_text,
        (CASE WHEN a.id IS NULL THEN '還沒確認' ELSE a.name || '，' || to_char(a.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || '，第 ' || a.version || ' 版' END)::text AS agree_text,
        (CASE WHEN a.id IS NULL THEN '' ELSE a.name || ' 在 ' || to_char(a.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || ' 確認了第 ' || a.version || ' 版' END)::text AS agreed_text,
        (t.open)::integer AS unfinished,
        (t.total - t.open)::integer AS finished,
        (CASE WHEN t.total = 0 THEN '還沒有留言' ELSE '都已修改' END)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (a.created_at)::timestamp with time zone AS created_at
   FROM (SELECT DISTINCT d.request_id FROM design.design d) b
   LEFT JOIN LATERAL (SELECT d.key FROM design.design d WHERE d.request_id = b.request_id AND d.type IN ('link', 'stop') ORDER BY d.id DESC LIMIT 1) l ON true
   LEFT JOIN LATERAL (SELECT c.* FROM (SELECT d.* FROM design.design d WHERE d.request_id = b.request_id AND d.type IN ('agree', 'cancel') ORDER BY d.id DESC LIMIT 1) c WHERE c.type = 'agree') a ON true
   CROSS JOIN LATERAL (SELECT count(*) AS times, max(d.created_at) AS last_at FROM design.design d WHERE d.request_id = b.request_id AND d.type = 'open' AND d.actor_no IS NULL) o
   CROSS JOIN LATERAL (
        SELECT count(*) AS total, count(*) FILTER (WHERE s.type IS DISTINCT FROM 'done') AS still,
               count(*) FILTER (WHERE NOT (s.type IS NOT DISTINCT FROM 'done' AND COALESCE(s.version, 0) > 0)) AS open
          FROM design.design n
          LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
          LEFT JOIN LATERAL (SELECT q.type, q.version FROM design.design q WHERE q.parent_id = n.id AND (q.type IN ('done', 'undone') OR q.type = 'reply' AND q.actor_no IS NULL) ORDER BY q.id DESC LIMIT 1) s ON true
         WHERE n.request_id = b.request_id AND n.type = 'note' AND g.type IS DISTINCT FROM 'drop'
       ) t
UNION ALL
 SELECT (k.type)::character varying(20) AS type,
        (d.key)::character varying(64) AS id,
        (d.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (d.key)::character varying(64) AS key,
        (NULL)::integer AS version,
        (d.actor_no IS NOT NULL)::boolean AS us,
        (CASE WHEN d.actor_no IS NULL THEN 'given' ELSE 'version' END)::character varying(20) AS sees,
        (NULL)::character varying(64) AS author,
        (d.actor_no)::character varying(40) AS actor_no,
        (NULL)::character varying(255) AS who,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (NULL)::boolean AS edited,
        (NULL)::boolean AS gone,
        (NULL)::integer AS done,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (d.created_at)::timestamp with time zone AS created_at
   FROM pass d
   CROSS JOIN LATERAL (VALUES (CASE WHEN d.type = 'open' THEN 'frame' ELSE 'seat' END), (CASE WHEN d.type = 'link' THEN 'link' END)) k(type)
  WHERE k.type IS NOT NULL
UNION ALL
 SELECT (k.type)::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (n.id)::character varying(64) AS note_id,
        (n.no)::integer AS no,
        (k.key)::character varying(64) AS key,
        (n.version)::integer AS version,
        (n.actor_no IS NOT NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (COALESCE(n.actor_no, n.guest, ''))::character varying(64) AS author,
        (n.actor_no)::character varying(40) AS actor_no,
        (COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (n.actor_no)::text), n.actor_no, n.name, ''))::character varying(255) AS who,
        (to_char(n.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(e.body, n.body, ''))::text AS body,
        (COALESCE(n.page, ''))::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (COALESCE(n.screen, ''))::character varying(200) AS screen,
        (COALESCE(n.spot, ''))::character varying(2000) AS spot,
        (COALESCE(trim_scale(n.x)::text, ''))::text AS x,
        (COALESCE(trim_scale(n.y)::text, ''))::text AS y,
        (e.body IS NOT NULL)::boolean AS edited,
        (g.type IS NOT DISTINCT FROM 'drop')::boolean AS gone,
        (CASE WHEN s.type = 'done' THEN s.version ELSE 0 END)::integer AS done,
        (COALESCE(h.picture_ids, '{}'))::text[] AS picture_ids,
        (COALESCE(h.picture_names, '{}'))::text[] AS picture_names,
        (COALESCE(h.file_ids, '{}'))::text[] AS file_ids,
        (COALESCE(h.file_names, '{}'))::text[] AS file_names,
        (COALESCE(h.file_sizes, '{}'))::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (CASE WHEN s.type = 'done' AND s.version > 0 THEN 'done' ELSE 'open' END)::character varying(10) AS state,
        (CASE WHEN s.type = 'done' AND s.version > 0 THEN '第 ' || s.version || ' 版已修改' ELSE '' END)::text AS done_text,
        (concat_ws('，', NULLIF(concat_ws('，', NULLIF(n.page_name, ''), NULLIF(n.screen, '')), ''), '第 ' || n.version || ' 版', CASE WHEN e.body IS NOT NULL THEN '改過' END))::text AS place,
        (k.us AND CASE WHEN s.type = 'done' AND s.version > 0 THEN 'done' ELSE 'open' END = 'open')::boolean AS can_done,
        (k.us AND CASE WHEN s.type = 'done' AND s.version > 0 THEN 'done' ELSE 'open' END = 'done')::boolean AS can_undone,
        (n.created_at)::timestamp with time zone AS created_at
   FROM (SELECT d.*, row_number() OVER (PARTITION BY d.request_id ORDER BY d.id) AS no FROM design.design d WHERE d.type = 'note') n
   LEFT JOIN LATERAL (SELECT q.body FROM design.design q WHERE q.type = 'edit' AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) e ON true
   LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
   LEFT JOIN LATERAL (SELECT q.type, q.version FROM design.design q WHERE q.parent_id = n.id AND (q.type IN ('done', 'undone') OR q.type = 'reply' AND q.actor_no IS NULL) ORDER BY q.id DESC LIMIT 1) s ON true
   CROSS JOIN LATERAL (SELECT array_agg('note-' || h.id ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_names, array_agg(h.size ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_sizes,
                array_agg('note-' || h.id ORDER BY h.id) FILTER (WHERE h.picture) AS picture_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE h.picture) AS picture_names
           FROM (SELECT f.id, f.name::text AS name, CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END AS size, lower(f.name) ~ '\.(png|jpe?g|gif|webp)$' AS picture FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id) h) h
   CROSS JOIN LATERAL (
        SELECT 'note' AS type, NULL::character varying(64) AS key, false AS us
        UNION ALL
        SELECT 'thread', w.key, w.actor_no IS NOT NULL FROM pass w WHERE w.type <> 'open' AND w.request_id = n.request_id
       ) k
  WHERE k.type = 'note' OR g.type IS DISTINCT FROM 'drop'
UNION ALL
 SELECT ('reply')::character varying(20) AS type,
        (r.id)::character varying(64) AS id,
        (r.request_id)::integer AS case_id,
        (r.parent_id)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (r.actor_no IS NOT NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (COALESCE(r.actor_no, r.guest, ''))::character varying(64) AS author,
        (r.actor_no)::character varying(40) AS actor_no,
        (r.who)::character varying(255) AS who,
        (r.at_text)::character varying(16) AS at_text,
        (r.body)::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (r.edited)::boolean AS edited,
        (r.gone)::boolean AS gone,
        (NULL)::integer AS done,
        (COALESCE(r.picture_ids, '{}'))::text[] AS picture_ids,
        (COALESCE(r.picture_names, '{}'))::text[] AS picture_names,
        (COALESCE(r.file_ids, '{}'))::text[] AS file_ids,
        (COALESCE(r.file_names, '{}'))::text[] AS file_names,
        (COALESCE(r.file_sizes, '{}'))::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (r.created_at)::timestamp with time zone AS created_at
   FROM said r
UNION ALL
 SELECT ('agree')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (n.version)::integer AS version,
        (n.actor_no IS NOT NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (NULL)::character varying(64) AS author,
        (n.actor_no)::character varying(40) AS actor_no,
        (COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (n.actor_no)::text), n.actor_no, n.name, ''))::character varying(255) AS who,
        (to_char(n.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (CASE WHEN n.type = 'cancel' THEN '取消確認樣品' WHEN n.actor_no IS NULL THEN '確認了樣品第 ' || n.version || ' 版' ELSE '客戶確認了樣品第 ' || n.version || ' 版' END)::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (NULL)::boolean AS edited,
        (NULL)::boolean AS gone,
        (NULL)::integer AS done,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type IN ('agree', 'cancel')
UNION ALL
 SELECT ('see')::character varying(20) AS type,
        (n.request_id || '-' || md5(COALESCE(n.page, '') || COALESCE(n.sign, '')))::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (NULL)::character varying(64) AS author,
        (NULL)::character varying(40) AS actor_no,
        (NULL)::character varying(255) AS who,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (n.page)::character varying(400) AS page,
        (n.sign)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (NULL)::boolean AS edited,
        (NULL)::boolean AS gone,
        (NULL)::integer AS done,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type = 'see'
UNION ALL
 SELECT ('file')::character varying(20) AS type,
        ('note-' || n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (n.parent_id)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(20) AS sees,
        (NULL)::character varying(64) AS author,
        (NULL)::character varying(40) AS actor_no,
        (NULL)::character varying(255) AS who,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (NULL)::boolean AS edited,
        (NULL)::boolean AS gone,
        (NULL)::integer AS done,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (n.name)::character varying(255) AS name,
        (n.content)::bytea AS content,
        (n.content_type)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (NULL)::integer AS unfinished,
        (NULL)::integer AS finished,
        (NULL)::text AS empty_text,
        (NULL)::character varying(10) AS state,
        (NULL)::text AS done_text,
        (NULL)::text AS place,
        (NULL)::boolean AS can_done,
        (NULL)::boolean AS can_undone,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type = 'file'
  ORDER BY created_at, no;

COMMENT ON VIEW design.vw_design IS 'Design 那一頁要讀的每一列，以 type 區分，照發生的順序排（同一刻照留言的號碼）；案件的頁（pm.vw_pm）也讀它。';

COMMENT ON COLUMN design.vw_design.type IS 'book＝一個案件的 Design 現在怎樣，還沒有人用過的案件沒有這一列；seat＝打開那一頁的人用的代號：是誰、哪一個案件（客戶的網址，或人員打開時拿到的）；link＝seat 裡是客戶的網址的，確認、取消確認照它；frame＝中間那一格拿樣品的檔用的代號；note＝一則留言，刪掉的也在；thread＝畫面上列的一則留言：刪掉的不列；reply＝一則回覆；agree＝確認或取消確認了一次；see＝客戶看過的一頁；file＝留言或回覆附的一個檔。';

COMMENT ON COLUMN design.vw_design.id IS '[book] 案件的編號。[seat][link][frame] 那個代號。[note][thread][reply][agree] design 那一列的編號。[file] 下載用的編號：「note-」接 design 那一列的編號。[see] 案件的編號、「-」、那一頁和它的指紋接起來的 md5：同一個案件同一頁同一個內容是同一個編號。';

COMMENT ON COLUMN design.vw_design.case_id IS '哪一個案件：request 的編號。';

COMMENT ON COLUMN design.vw_design.note_id IS '[note][thread] 自己。[reply] 回覆哪一則留言。[file] 附在哪一則留言或回覆。';

COMMENT ON COLUMN design.vw_design.no IS '[note][thread] 這個案件的第幾則，刪掉的也佔一號。';

COMMENT ON COLUMN design.vw_design.key IS '[book] 客戶現在的網址裡的代號；停用了、還沒給過是空的。[seat][link][frame] 那個代號。[thread] 拿哪一個代號的人看的；一則留言，每一個還能用的代號一列。';

COMMENT ON COLUMN design.vw_design.version IS '[book] 客戶確認到第幾版；沒有確認是空的。[note][thread] 寫在第幾版。[agree] 第幾版。';

COMMENT ON COLUMN design.vw_design.us IS '[seat][link][frame] 是不是公司的人。[note][thread][reply][agree] 是不是公司的人做的。';

COMMENT ON COLUMN design.vw_design.sees IS '[seat][link][frame] 看得到哪些版本，就是 pm.vw_pm 的 type：version＝每一版（公司的人）；given＝給過客戶的（客戶）。';

COMMENT ON COLUMN design.vw_design.author IS '[note][thread][reply] 寫的人用來認自己的代號：公司的人是 AD，客戶是他那台瀏覽器的代號。';

COMMENT ON COLUMN design.vw_design.actor_no IS '[seat][frame] 哪一位人員打開的：人員的 AD；客戶是空的。[note][thread][reply][agree] 公司的人做的：人員的 AD；客戶做的是空的。';

COMMENT ON COLUMN design.vw_design.who IS '[note][thread][reply][agree] 誰：人員的姓名，或客戶填的名字。[book] 誰確認的。';

COMMENT ON COLUMN design.vw_design.at_text IS '[note][thread][reply][agree] 時間，公司設定的時區。[book] 確認的時間。';

COMMENT ON COLUMN design.vw_design.body IS '[note][thread][reply] 現在寫的字：改過的是最後一次改的。[agree] 做了什麼。';

COMMENT ON COLUMN design.vw_design.page IS '[note][thread][see] 哪一頁：樣品裡的檔。';

COMMENT ON COLUMN design.vw_design.sign IS '[see] 看的時候那一頁內容的指紋。';

COMMENT ON COLUMN design.vw_design.screen IS '[note][thread] 哪一張畫面的名稱；整頁是空字串。';

COMMENT ON COLUMN design.vw_design.spot IS '[note][thread] 指著哪一個東西；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.x IS '[note][thread] 指的位置在那個東西的橫向多少；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.y IS '[note][thread] 指的位置在那個東西的直向多少；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.edited IS '[note][thread][reply] 改過沒有。';

COMMENT ON COLUMN design.vw_design.gone IS '[note][thread][reply] 刪掉了沒；留言刪掉，它的回覆也算刪掉。thread 一律是沒刪掉的。';

COMMENT ON COLUMN design.vw_design.done IS '[note][thread] 第幾版已修改；待修改是 0。';

COMMENT ON COLUMN design.vw_design.picture_ids IS '[note][thread][reply] 附的圖片（png、jpg、gif、webp），每一張下載用的編號（前面有 note-）；沒有是空陣列。';

COMMENT ON COLUMN design.vw_design.picture_names IS '[note][thread][reply] 每一張圖片的檔名，順序同 picture_ids。';

COMMENT ON COLUMN design.vw_design.file_ids IS '[note][thread][reply] 附的其他檔，每一個下載用的編號（前面有 note-）；沒有是空陣列。';

COMMENT ON COLUMN design.vw_design.file_names IS '[note][thread][reply] 每一個檔的檔名，順序同 file_ids。';

COMMENT ON COLUMN design.vw_design.file_sizes IS '[note][thread][reply] 每一個檔的大小寫成的字，順序同 file_ids。';

COMMENT ON COLUMN design.vw_design.name IS '[file] 檔名。';

COMMENT ON COLUMN design.vw_design.content IS '[file] 檔案的內容。';

COMMENT ON COLUMN design.vw_design.content_type IS '[file] 檔案的種類。';

COMMENT ON COLUMN design.vw_design.look_text IS '[book] 樣品查看紀錄：「看過 N 次，最後 <時間>；留言 N 則，N 則待修改」或「還沒看過」。';

COMMENT ON COLUMN design.vw_design.agree_text IS '[book] 客戶確認：「<誰>，<時間>，第 N 版」或「還沒確認」。';

COMMENT ON COLUMN design.vw_design.agreed_text IS '[book] 客戶確認了哪一版寫成的一句；沒有確認是空字串。';

COMMENT ON COLUMN design.vw_design.unfinished IS '[book] 留言旁邊寫待修改的有幾則（state 是 open 的 thread）。';

COMMENT ON COLUMN design.vw_design.finished IS '[book] 留言旁邊寫已修改的有幾則（state 是 done 的 thread）。';

COMMENT ON COLUMN design.vw_design.empty_text IS '[book] 「待修改」那一頁沒有留言時寫的那一行：一則留言都沒有是「還沒有留言」，其他是「都已修改」。';

COMMENT ON COLUMN design.vw_design.state IS '[note][thread] open＝待修改；done＝已修改（標了已修改，之後客戶沒有再回覆）。';

COMMENT ON COLUMN design.vw_design.done_text IS '[note][thread] 「第 N 版已修改」；待修改是空字串。';

COMMENT ON COLUMN design.vw_design.place IS '[note][thread] 寫在哪裡寫成的一句：很多頁的樣品先寫那一頁的名稱，再寫哪一張畫面、第幾版，改過的最後寫「改過」，用「，」隔開。';

COMMENT ON COLUMN design.vw_design.can_done IS '[thread] 拿這個代號的人能不能把這一則標為已修改：公司的人，而且它待修改。';

COMMENT ON COLUMN design.vw_design.can_undone IS '[thread] 拿這個代號的人能不能把這一則標為待修改：公司的人，而且它已修改。';

COMMENT ON COLUMN design.vw_design.created_at IS '那一列建立的時刻；[book] 確認的時刻，沒有確認是空的。';

GRANT SELECT ON design.vw_design TO kunigo;

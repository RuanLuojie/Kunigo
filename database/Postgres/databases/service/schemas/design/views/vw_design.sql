-- Design 那一頁讀的唯一一支：從 design 的列算出現在的網址、留言、確認，以 type 區分
CREATE VIEW design.vw_design WITH (security_invoker = true) AS
-- 一個案件的 Design 現在怎樣：客戶的網址、看過幾次、留言幾則、確認到第幾版
 SELECT ('book')::character varying(20) AS type,
        (b.request_id)::character varying(64) AS id,
        (b.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (l.key)::character varying(64) AS key,
        (a.version)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(64) AS guest,
        (NULL)::character varying(40) AS actor_no,
        (a.name)::character varying(255) AS who,
        (to_char(a.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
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
        (NULL)::text AS pictures,
        (NULL)::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (CASE WHEN o.times = 0 THEN '還沒看過' ELSE '看過 ' || o.times || ' 次，最後 ' || to_char(o.last_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || '；留言 ' || t.total || ' 則，' || t.still || ' 則還沒改好' END)::text AS look_text,
        (CASE WHEN a.id IS NULL THEN '還沒確認' ELSE a.name || '，' || to_char(a.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || '，第 ' || a.version || ' 版' END)::text AS agree_text,
        (CASE WHEN a.id IS NULL THEN '' ELSE a.name || ' 在 ' || to_char(a.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || ' 確認了第 ' || a.version || ' 版' END)::text AS agreed_text,
        (a.created_at)::timestamp with time zone AS created_at
   FROM (SELECT DISTINCT d.request_id FROM design.design d) b
   LEFT JOIN LATERAL (SELECT d.key FROM design.design d WHERE d.request_id = b.request_id AND d.type IN ('link', 'stop') ORDER BY d.id DESC LIMIT 1) l ON true
   -- 確認：最後一次是確認才算，取消了就沒有
   LEFT JOIN LATERAL (SELECT c.* FROM (SELECT d.* FROM design.design d WHERE d.request_id = b.request_id AND d.type IN ('agree', 'cancel') ORDER BY d.id DESC LIMIT 1) c WHERE c.type = 'agree') a ON true
   CROSS JOIN LATERAL (SELECT count(*) AS times, max(d.created_at) AS last_at FROM design.design d WHERE d.request_id = b.request_id AND d.type = 'open') o
   CROSS JOIN LATERAL (
        SELECT count(*) AS total, count(*) FILTER (WHERE s.type IS DISTINCT FROM 'done') AS still
          FROM design.design n
          LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
          LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.parent_id = n.id AND (q.type IN ('done', 'undone') OR q.type = 'reply' AND q.actor_no IS NULL) ORDER BY q.id DESC LIMIT 1) s ON true
         WHERE n.request_id = b.request_id AND n.type = 'note' AND g.type IS DISTINCT FROM 'drop'
       ) t
UNION ALL
-- 網址裡的代號對到哪一個案件：客戶現在的網址，和公司的人一天內的代號
 SELECT ('seat')::character varying(20) AS type,
        (d.key)::character varying(64) AS id,
        (d.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (d.key)::character varying(64) AS key,
        (NULL)::integer AS version,
        (d.type = 'pass')::boolean AS us,
        (NULL)::character varying(64) AS guest,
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
        (NULL)::text AS pictures,
        (NULL)::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (d.created_at)::timestamp with time zone AS created_at
   FROM design.design d
  WHERE d.type = 'pass' AND d.created_at > now() - interval '1 day'
     OR d.type = 'link' AND NOT EXISTS (SELECT 1 FROM design.design x WHERE x.request_id = d.request_id AND x.type IN ('link', 'stop') AND x.id > d.id)
UNION ALL
-- 一則留言現在的樣子；號碼照寫的順序，刪掉的也佔一號
 SELECT ('note')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (n.id)::character varying(64) AS note_id,
        (n.no)::integer AS no,
        (NULL)::character varying(64) AS key,
        (n.version)::integer AS version,
        (n.actor_no IS NOT NULL)::boolean AS us,
        (n.guest)::character varying(64) AS guest,
        (n.actor_no)::character varying(40) AS actor_no,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = n.actor_no LIMIT 1), n.actor_no, n.name, ''))::character varying(255) AS who,
        (to_char(n.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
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
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', 'note-' || f.id, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id AND lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb))::text AS pictures,
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', 'note-' || f.id, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id AND NOT lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb))::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (n.created_at)::timestamp with time zone AS created_at
   FROM (SELECT d.*, row_number() OVER (PARTITION BY d.request_id ORDER BY d.id) AS no FROM design.design d WHERE d.type = 'note') n
   LEFT JOIN LATERAL (SELECT q.body FROM design.design q WHERE q.type = 'edit' AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) e ON true
   LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
   -- 改好了沒：公司的人最後標的那一次；之後客戶又回覆，回到還沒改好
   LEFT JOIN LATERAL (SELECT q.type, q.version FROM design.design q WHERE q.parent_id = n.id AND (q.type IN ('done', 'undone') OR q.type = 'reply' AND q.actor_no IS NULL) ORDER BY q.id DESC LIMIT 1) s ON true
UNION ALL
-- 一則回覆現在的樣子；它回的那一則留言刪掉了，它也算刪掉
 SELECT ('reply')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (n.parent_id)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (n.actor_no IS NOT NULL)::boolean AS us,
        (n.guest)::character varying(64) AS guest,
        (n.actor_no)::character varying(40) AS actor_no,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = n.actor_no LIMIT 1), n.actor_no, n.name, ''))::character varying(255) AS who,
        (to_char(n.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(e.body, n.body, ''))::text AS body,
        (NULL)::character varying(400) AS page,
        (NULL)::character varying(64) AS sign,
        (NULL)::character varying(200) AS screen,
        (NULL)::character varying(2000) AS spot,
        (NULL)::text AS x,
        (NULL)::text AS y,
        (e.body IS NOT NULL)::boolean AS edited,
        (g.type IS NOT DISTINCT FROM 'drop' OR up.type IS NOT DISTINCT FROM 'drop')::boolean AS gone,
        (NULL)::integer AS done,
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', 'note-' || f.id, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id AND lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb))::text AS pictures,
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', 'note-' || f.id, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM design.design f WHERE f.type = 'file' AND f.parent_id = n.id AND NOT lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb))::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
   LEFT JOIN LATERAL (SELECT q.body FROM design.design q WHERE q.type = 'edit' AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) e ON true
   LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.id ORDER BY q.id DESC LIMIT 1) g ON true
   LEFT JOIN LATERAL (SELECT q.type FROM design.design q WHERE q.type IN ('drop', 'back') AND q.parent_id = n.parent_id ORDER BY q.id DESC LIMIT 1) up ON true
  WHERE n.type = 'reply'
UNION ALL
-- 確認、取消確認過的每一次
 SELECT ('agree')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (n.version)::integer AS version,
        (n.actor_no IS NOT NULL)::boolean AS us,
        (NULL)::character varying(64) AS guest,
        (n.actor_no)::character varying(40) AS actor_no,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = n.actor_no LIMIT 1), n.actor_no, n.name, ''))::character varying(255) AS who,
        (to_char(n.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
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
        (NULL)::text AS pictures,
        (NULL)::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type IN ('agree', 'cancel')
UNION ALL
-- 客戶看過的一頁
 SELECT ('see')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (NULL)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(64) AS guest,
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
        (NULL)::text AS pictures,
        (NULL)::text AS files,
        (NULL)::character varying(255) AS name,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type = 'see'
UNION ALL
-- 留言或回覆附的一個檔
 SELECT ('file')::character varying(20) AS type,
        (n.id)::character varying(64) AS id,
        (n.request_id)::integer AS case_id,
        (n.parent_id)::character varying(64) AS note_id,
        (NULL)::integer AS no,
        (NULL)::character varying(64) AS key,
        (NULL)::integer AS version,
        (NULL)::boolean AS us,
        (NULL)::character varying(64) AS guest,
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
        (NULL)::text AS pictures,
        (NULL)::text AS files,
        (n.name)::character varying(255) AS name,
        (n.content)::bytea AS content,
        (n.content_type)::character varying(100) AS content_type,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::text AS agreed_text,
        (n.created_at)::timestamp with time zone AS created_at
   FROM design.design n
  WHERE n.type = 'file';

COMMENT ON VIEW design.vw_design IS 'Design 那一頁要讀的每一列，以 type 區分；案件的頁（pm.vw_pm）也讀它。';

COMMENT ON COLUMN design.vw_design.type IS 'book＝一個案件的 Design 現在怎樣，還沒有人用過的案件沒有這一列；seat＝網址裡的代號對到哪一個案件；note＝一則留言；reply＝一則回覆；agree＝確認或取消確認了一次；see＝客戶看過的一頁；file＝留言或回覆附的一個檔。';

COMMENT ON COLUMN design.vw_design.id IS '[book] 案件的編號。[seat] 那個代號。[note][reply][agree][see][file] design 那一列的編號。';

COMMENT ON COLUMN design.vw_design.case_id IS '哪一個案件：request 的編號。';

COMMENT ON COLUMN design.vw_design.note_id IS '[note] 自己。[reply] 回覆哪一則留言。[file] 附在哪一則留言或回覆。';

COMMENT ON COLUMN design.vw_design.no IS '[note] 這個案件的第幾則，刪掉的也佔一號。';

COMMENT ON COLUMN design.vw_design.key IS '[book] 客戶現在的網址裡的代號；停用了、還沒給過是空的。[seat] 那個代號。';

COMMENT ON COLUMN design.vw_design.version IS '[book] 客戶確認到第幾版；沒有確認是空的。[note] 寫在第幾版。[agree] 第幾版。';

COMMENT ON COLUMN design.vw_design.us IS '[seat] 是不是公司的人。[note][reply][agree] 是不是公司的人做的。';

COMMENT ON COLUMN design.vw_design.guest IS '[note][reply] 客戶那台瀏覽器的代號；公司的人寫的是空的。';

COMMENT ON COLUMN design.vw_design.actor_no IS '[note][reply][agree] 公司的人做的：人員的 AD；客戶做的是空的。';

COMMENT ON COLUMN design.vw_design.who IS '[note][reply][agree] 誰：人員的姓名，或客戶填的名字。[book] 誰確認的。';

COMMENT ON COLUMN design.vw_design.at_text IS '[note][reply][agree] 時間，台北時間。[book] 確認的時間。';

COMMENT ON COLUMN design.vw_design.body IS '[note][reply] 現在寫的字：改過的是最後一次改的。[agree] 做了什麼。';

COMMENT ON COLUMN design.vw_design.page IS '[note][see] 哪一頁：樣品裡的檔。';

COMMENT ON COLUMN design.vw_design.sign IS '[see] 看的時候那一頁內容的指紋。';

COMMENT ON COLUMN design.vw_design.screen IS '[note] 哪一張畫面的名稱；整頁是空字串。';

COMMENT ON COLUMN design.vw_design.spot IS '[note] 指著哪一個東西；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.x IS '[note] 指的位置在那個東西的橫向多少；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.y IS '[note] 指的位置在那個東西的直向多少；沒有指出位置是空字串。';

COMMENT ON COLUMN design.vw_design.edited IS '[note][reply] 改過沒有。';

COMMENT ON COLUMN design.vw_design.gone IS '[note][reply] 刪掉了沒；留言刪掉，它的回覆也算刪掉。';

COMMENT ON COLUMN design.vw_design.done IS '[note] 第幾版改好了；還沒改好是 0。';

COMMENT ON COLUMN design.vw_design.pictures IS '[note][reply] 附的圖片（png、jpg、gif、webp），JSON 陣列的文字：每一個是下載用的編號 id（前面有 note-）、檔名 name、大小寫成的字 size。';

COMMENT ON COLUMN design.vw_design.files IS '[note][reply] 附的其他檔，形狀跟 pictures 一樣。';

COMMENT ON COLUMN design.vw_design.name IS '[file] 檔名。';

COMMENT ON COLUMN design.vw_design.content IS '[file] 檔案的內容。';

COMMENT ON COLUMN design.vw_design.content_type IS '[file] 檔案的種類。';

COMMENT ON COLUMN design.vw_design.look_text IS '[book] 客戶看樣品：「看過 N 次，最後 <時間>；留言 N 則，N 則還沒改好」或「還沒看過」。';

COMMENT ON COLUMN design.vw_design.agree_text IS '[book] 客戶確認：「<誰>，<時間>，第 N 版」或「還沒確認」。';

COMMENT ON COLUMN design.vw_design.agreed_text IS '[book] 客戶確認了哪一版寫成的一句；沒有確認是空字串。';

COMMENT ON COLUMN design.vw_design.created_at IS '那一列建立的時刻；[book] 確認的時刻，沒有確認是空的。';

GRANT SELECT ON design.vw_design TO kunigo;

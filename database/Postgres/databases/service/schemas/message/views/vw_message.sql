-- 通訊畫面要的每一列，照登入的那一位算：
--   room：一個對話一列。跟自己、每一位同事（辦好的，或跟自己傳過訊息的）、自己在裡面的每一個群組；
--         帶名稱、最後一則的時刻、清單的順序（自己第一，其他照最後一則新的在前，沒傳過的照名字），和搜尋比對的字（名稱、群組裡每個人的名字、每一則的字）；
--         跟一個人的對話，那個人的帳號刪除、停用了就帶不能再傳的原因，每個對話帶版本（有變動就換），畫面拿它判斷要不要重畫
--   text、photo、file、card：還沒刪的每一則。字是最後一次修改的；帶傳的人、時間、回覆的那一則（刪掉了寫「這則訊息已刪除」）、轉發的、釘選的時刻，和搜尋比對的字
-- 比對的字都換成半形、小寫（NFKC），站台把打的字也換成一樣的再比，不分大小寫、全形半形。
CREATE VIEW message.vw_message WITH (security_invoker = true) AS
WITH me AS (
    SELECT NULLIF(current_setting('app.account_id', true), '')::int AS id
), person AS (
    SELECT p.id, (p.name)::text AS name, p.state
      FROM principal.vw_principal AS p
     WHERE (p.type)::text = 'user'
), said AS (
    -- 每一則：現在的字是最後一次修改的；最後一次釘選、取消釘選是釘選，那就是釘選的時刻
    SELECT m.id, m.type, m.room_id, m.reply_id, m.source_id, m.member_ids, m.name, m.content_type, m.size, m.width, m.height, m.secret, m.account_id, m.created_at, m.updated_at,
           COALESCE((SELECT e.text FROM message.message AS e WHERE e.message_id = m.id AND (e.type)::text = 'edit' ORDER BY e.id DESC LIMIT 1), m.text) AS text,
           (SELECT CASE WHEN (x.type)::text = 'pin' THEN x.created_at END FROM message.message AS x
             WHERE x.message_id = m.id AND (x.type)::text IN ('pin', 'unpin') ORDER BY x.id DESC LIMIT 1) AS pinned_at,
           EXISTS (SELECT 1 FROM message.message AS d WHERE d.message_id = m.id AND (d.type)::text = 'delete') AS gone,
           CASE WHEN m.room_id IS NOT NULL THEN 'g' || m.room_id
                ELSE 'p' || COALESCE((SELECT u FROM unnest(m.member_ids) AS u WHERE u <> (SELECT id FROM me) LIMIT 1), (SELECT id FROM me)) END AS room_key
      FROM message.message AS m
     WHERE (m.type)::text IN ('text', 'photo', 'file', 'card')
), worded AS (
    -- 一則拿來引用、找的字：帳密是名稱和帳號，圖片、文件是檔名
    SELECT s.*,
           CASE (s.type)::text WHEN 'card' THEN s.name || ' ' || s.text WHEN 'text' THEN s.text ELSE (s.name)::text END AS word
      FROM said AS s
), live AS (
    SELECT w.* FROM worded AS w WHERE NOT w.gone
), room AS (
    SELECT -p.id::bigint AS id, 'p' || p.id AS room_key, 'one'::text AS room_type, p.id AS peer_id, p.name, '（自己）'::text AS tail, NULL::integer AS member_count, ''::text AS member_names, p.state AS peer_state
      FROM person AS p
     WHERE p.id = (SELECT id FROM me)
    UNION ALL
    SELECT -p.id::bigint, 'p' || p.id, 'one', p.id, p.name, '', NULL, '', p.state
      FROM person AS p
     WHERE p.id <> (SELECT id FROM me)
       AND (p.state = 'ready' OR EXISTS (SELECT 1 FROM live AS l WHERE l.room_key = 'p' || p.id))
    UNION ALL
    SELECT g.id, 'g' || g.id, 'group', NULL, COALESCE(NULLIF((g.name)::text, ''), n.names, ''), '', cardinality(g.member_ids), COALESCE(n.names, ''), NULL
      FROM message.message AS g
     CROSS JOIN LATERAL (SELECT string_agg(p.name, '、' ORDER BY k.at) AS names
                           FROM unnest(g.member_ids) WITH ORDINALITY AS k(uid, at)
                           JOIN person AS p ON p.id = k.uid
                          WHERE k.uid <> (SELECT id FROM me)) AS n
     WHERE (g.type)::text = 'group' AND (SELECT id FROM me) = ANY (g.member_ids)
), stamp AS (
    -- 每個對話的版本：最新一列的編號和列數；傳、改、刪、釘選、復原刪除、建群組都會讓它變
    SELECT CASE WHEN (m.type)::text = 'group' THEN 'g' || m.id
                WHEN m.room_id IS NOT NULL THEN 'g' || m.room_id
                ELSE 'p' || COALESCE((SELECT u FROM unnest(m.member_ids) AS u WHERE u <> (SELECT id FROM me) LIMIT 1), (SELECT id FROM me)) END AS room_key,
           max(m.id) || '-' || count(*) AS mark
      FROM message.message AS m
     GROUP BY 1
), tally AS (
    SELECT l.room_key, max(l.created_at) AS last_at, string_agg(l.word, E'\n' ORDER BY l.id) AS words
      FROM live AS l
     GROUP BY l.room_key
)
SELECT r.id,
       ('room')::character varying(20) AS type,
       r.room_key,
       r.room_type,
       r.peer_id,
       r.name,
       r.tail,
       left(r.name, 1) AS letter,
       r.member_count,
       CASE WHEN r.room_type = 'group' THEN r.member_count || ' 人' ELSE '' END AS member_text,
       r.member_names,
       CASE WHEN r.tail <> '' OR r.room_type = 'group' OR t.last_at IS NOT NULL THEN 'listed' ELSE 'hidden' END AS state,
       CASE WHEN r.tail <> '' THEN '0'
            WHEN t.last_at IS NOT NULL THEN '1' || to_char(4102444800000000 - (extract(epoch FROM t.last_at) * 1000000)::bigint, 'FM0000000000000000')
            ELSE '2' || r.name END AS position,
       t.last_at,
       NULL::integer AS account_id,
       false AS mine,
       NULL::character varying(16) AS at_text,
       NULL::text AS text,
       NULL::text AS title,
       NULL::text AS size_text,
       NULL::character varying(100) AS content_type,
       NULL::bytea AS content,
       NULL::integer AS width,
       NULL::integer AS height,
       NULL::text AS secret,
       NULL::bigint AS reply_id,
       NULL::text AS reply_name,
       NULL::text AS reply_text,
       false AS forwarded,
       NULL::timestamp with time zone AS pinned_at,
       NULL::text AS word,
       lower(normalize(r.name || E'\n' || r.member_names || E'\n' || COALESCE(t.words, ''), NFKC)) AS find_text,
       lower(normalize(r.name || E'\n' || r.member_names, NFKC)) AS seek_text,
       CASE r.peer_state WHEN 'deleted' THEN r.name || ' 的帳號已刪除，不能再傳訊息'
                         WHEN 'suspended' THEN r.name || ' 的帳號已停用，不能再傳訊息' ELSE '' END AS closed_text,
       COALESCE(s.mark, '') AS mark,
       NULL::timestamp with time zone AS created_at,
       NULL::timestamp with time zone AS updated_at
  FROM room AS r
  LEFT JOIN tally AS t ON t.room_key = r.room_key
  LEFT JOIN stamp AS s ON s.room_key = r.room_key
UNION ALL
SELECT l.id,
       l.type,
       l.room_key,
       NULL,
       NULL,
       COALESCE(p.name, ''),
       '',
       left(COALESCE(p.name, ''), 1),
       NULL,
       '',
       '',
       CASE WHEN l.pinned_at IS NOT NULL THEN 'pinned' ELSE 'plain' END,
       NULL,
       NULL,
       l.account_id,
       l.account_id = (SELECT id FROM me),
       (to_char(l.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16),
       l.text,
       (l.name)::text,
       CASE WHEN l.size >= 1048576 THEN round(l.size / 1048576.0, 1)::text || ' MB'
            WHEN l.size >= 1024 THEN round(l.size / 1024.0)::text || ' KB'
            WHEN l.size IS NOT NULL THEN l.size::text || ' B' END,
       l.content_type,
       (SELECT c.content FROM message.message AS c WHERE c.id = l.id),
       l.width,
       l.height,
       CASE WHEN l.secret IS NOT NULL THEN request.pgp_sym_decrypt(l.secret, current_setting('app.service_key')) END,
       l.reply_id,
       (SELECT COALESCE(q.name, '') FROM worded AS o LEFT JOIN person AS q ON q.id = o.account_id WHERE o.id = l.reply_id),
       (SELECT CASE WHEN o.gone THEN '這則訊息已刪除' ELSE split_part(o.word, E'\n', 1) END FROM worded AS o WHERE o.id = l.reply_id),
       l.source_id IS NOT NULL,
       l.pinned_at,
       l.word,
       lower(normalize(COALESCE(l.word, ''), NFKC)),
       NULL,
       NULL,
       NULL,
       l.created_at,
       l.updated_at
  FROM live AS l
  LEFT JOIN person AS p ON p.id = l.account_id;

COMMENT ON VIEW message.vw_message IS '通訊：room＝登入的那一位看得到的每一個對話（跟自己、每一位同事、自己在裡面的群組）；text、photo、file、card＝還沒刪的每一則，字是最後一次修改的。';

COMMENT ON COLUMN message.vw_message.id IS '[room] 群組是 group 那一列的編號，跟一個人的對話是那個人的帳號編號加負號；[text][photo][file][card] 那一則的編號。';

COMMENT ON COLUMN message.vw_message.type IS 'room＝一個對話；text＝字；photo＝圖片；file＝文件；card＝帳密。';

COMMENT ON COLUMN message.vw_message.room_key IS '哪一個對話：p 加那個人的帳號編號（跟自己是自己的），g 加群組的編號。';

COMMENT ON COLUMN message.vw_message.room_type IS '[room] one＝跟一個人（含自己），group＝群組。';

COMMENT ON COLUMN message.vw_message.peer_id IS '[room] 跟一個人的對話：那個人的帳號編號（跟自己是自己的）；群組是空的。';

COMMENT ON COLUMN message.vw_message.name IS '[room] 對話的名稱：那個人的名字，群組的名稱（沒取是其他人的名字用「、」接起來）；[text][photo][file][card] 傳的人的名字。';

COMMENT ON COLUMN message.vw_message.tail IS '[room] 名稱後面寫的字：跟自己的對話是「（自己）」，其他是空字串。';

COMMENT ON COLUMN message.vw_message.letter IS '頭像寫的字：名稱、傳的人的名字的第一個字。';

COMMENT ON COLUMN message.vw_message.member_count IS '[room] 群組有幾個人（含自己）；跟一個人的對話是空的。';

COMMENT ON COLUMN message.vw_message.member_text IS '[room] 群組名字後面寫的「N 人」；跟一個人的對話是空字串。';

COMMENT ON COLUMN message.vw_message.member_names IS '[room] 群組裡自己以外每個人的名字，用「、」接起來；跟一個人的對話是空字串。';

COMMENT ON COLUMN message.vw_message.state IS '[room] listed＝平常列在清單上（跟自己、群組、傳過訊息的），hidden＝沒傳過訊息的同事（搜尋名字符合才列）；[text][photo][file][card] pinned＝釘選了，plain＝沒有。';

COMMENT ON COLUMN message.vw_message.position IS '[room] 清單的順序，由小到大：跟自己第一，再來照最後一則的時刻新的在前，沒傳過的照名字。';

COMMENT ON COLUMN message.vw_message.last_at IS '[room] 最後一則的時刻；沒傳過是空的。';

COMMENT ON COLUMN message.vw_message.account_id IS '[text][photo][file][card] 傳的人的帳號編號。';

COMMENT ON COLUMN message.vw_message.mine IS '[text][photo][file][card] 是不是登入的那一位傳的（自己傳的才能修改、刪除）。';

COMMENT ON COLUMN message.vw_message.at_text IS '[text][photo][file][card] 傳的時間，台北時間 YYYY-MM-DD HH:MM。';

COMMENT ON COLUMN message.vw_message.text IS '[text] 現在的字（最後一次修改的）；[card] 那一組的帳號。';

COMMENT ON COLUMN message.vw_message.title IS '[photo][file] 檔名；[card] 那一組帳密的名稱。';

COMMENT ON COLUMN message.vw_message.size_text IS '[photo][file] 檔案大小，例 248 KB、1.2 MB。';

COMMENT ON COLUMN message.vw_message.content_type IS '[photo][file] 檔案的種類。';

COMMENT ON COLUMN message.vw_message.content IS '[photo][file] 檔案的內容；清單不讀，看圖片、下載時才讀。';

COMMENT ON COLUMN message.vw_message.width IS '[photo] 圖片原本的寬，像素。';

COMMENT ON COLUMN message.vw_message.height IS '[photo] 圖片原本的高，像素。';

COMMENT ON COLUMN message.vw_message.secret IS '[card] 那一組的密碼，解開的原文。';

COMMENT ON COLUMN message.vw_message.reply_id IS '[text][photo][file][card] 回覆的那一則的編號。';

COMMENT ON COLUMN message.vw_message.reply_name IS '[text][photo][file][card] 回覆的那一則是誰傳的。';

COMMENT ON COLUMN message.vw_message.reply_text IS '[text][photo][file][card] 回覆的那一則的字的第一行（圖片、文件是檔名，帳密是名稱和帳號）；那一則刪掉了是「這則訊息已刪除」。';

COMMENT ON COLUMN message.vw_message.forwarded IS '[text][photo][file][card] 是不是轉發來的。';

COMMENT ON COLUMN message.vw_message.pinned_at IS '[text][photo][file][card] 釘選的時刻；沒釘選是空的。';

COMMENT ON COLUMN message.vw_message.word IS '[text][photo][file][card] 拿來引用的字：字、檔名，帳密是名稱和帳號。';

COMMENT ON COLUMN message.vw_message.find_text IS '搜尋比對的字（半形、小寫）：[room] 名稱、群組裡每個人的名字、每一則的字；[text][photo][file][card] 那一則的字、檔名。';

COMMENT ON COLUMN message.vw_message.closed_text IS '[room] 不能再傳訊息時打字框寫的字：跟一個人的對話，那個人的帳號刪除、停用了；還能傳是空字串（新訊息、轉發只列空字串的）。';

COMMENT ON COLUMN message.vw_message.mark IS '[room] 對話的版本：最新一列的編號和列數；有人傳、改、刪、釘選就換，畫面拿它判斷要不要重畫；沒有任何一列是空字串。';

COMMENT ON COLUMN message.vw_message.seek_text IS '[room] 找名字比對的字（半形、小寫）：名稱和群組裡每個人的名字；轉發、新訊息的對話框用。';

COMMENT ON COLUMN message.vw_message.created_at IS '[text][photo][file][card] 傳的時刻。';

COMMENT ON COLUMN message.vw_message.updated_at IS '[text][photo][file][card] 那一列最後一次改動的時刻。';

GRANT SELECT ON message.vw_message TO kunigo;

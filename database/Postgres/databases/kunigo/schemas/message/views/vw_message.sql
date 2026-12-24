-- 通訊畫面的資料：照登入的那一位列出看得到的對話和每一則訊息
CREATE VIEW message.vw_message WITH (security_invoker = true) AS
WITH me AS (
    SELECT NULLIF(current_setting('app.account_id', true), '')::int AS id
), person AS (
    SELECT p.id, (p.name)::text AS name, p.state
      FROM principal.vw_principal AS p
     WHERE (p.type)::text = 'user'
), edited AS NOT MATERIALIZED (
    SELECT DISTINCT ON (e.message_id) e.message_id, e.text
      FROM message.message AS e
     WHERE (e.type)::text = 'edit'
     ORDER BY e.message_id, e.id DESC
), pinned AS NOT MATERIALIZED (
    SELECT DISTINCT ON (x.message_id) x.message_id, CASE WHEN (x.type)::text = 'pin' THEN x.created_at END AS pinned_at
      FROM message.message AS x
     WHERE (x.type)::text IN ('pin', 'unpin')
     ORDER BY x.message_id, x.id DESC
), live AS NOT MATERIALIZED (
    SELECT m.id, m.type, m.room_code, m.reply_id, m.source_id, m.name, m.content_type, m.size, m.width, m.height, m.secret, m.account_id, m.created_at, m.updated_at,
           COALESCE(e.text, m.text) AS text,
           CASE (m.type)::text WHEN 'card' THEN m.name || ' ' || m.text WHEN 'text' THEN COALESCE(e.text, m.text) ELSE (m.name)::text END AS word
      FROM message.message AS m
      LEFT JOIN edited AS e ON e.message_id = m.id
     WHERE (m.type)::text IN ('text', 'photo', 'file', 'card')
       AND NOT EXISTS (SELECT 1 FROM message.message AS d WHERE d.message_id = m.id AND (d.type)::text = 'delete')
), place AS (
    SELECT -p.id::bigint AS id, 'p' || p.id AS room_key, 'one'::text AS room_type, p.id AS peer_id, p.name, '（自己）'::text AS tail, NULL::integer AS member_count, ''::text AS member_names, p.state AS peer_state,
           NULL::bigint AS group_id, ARRAY[p.id] AS member_ids, message.pair_code(ARRAY[p.id]) AS room_code
      FROM person AS p
     WHERE p.id = (SELECT id FROM me)
    UNION ALL
    SELECT -p.id::bigint, 'p' || p.id, 'one', p.id, p.name, '', NULL, '', p.state,
           NULL, k.member_ids, message.pair_code(k.member_ids)
      FROM person AS p
     CROSS JOIN LATERAL (SELECT ARRAY[LEAST((SELECT id FROM me), p.id), GREATEST((SELECT id FROM me), p.id)] AS member_ids) AS k
     WHERE p.id <> (SELECT id FROM me)
    UNION ALL
    SELECT g.id, 'g' || g.id, 'group', NULL, COALESCE(NULLIF((g.name)::text, ''), n.names, ''), '', cardinality(g.member_ids), COALESCE(n.names, ''), NULL,
           g.id, g.member_ids, g.room_code
      FROM message.message AS g
     CROSS JOIN LATERAL (SELECT string_agg(p.name, '、' ORDER BY k.at) AS names
                           FROM unnest(g.member_ids) WITH ORDINALITY AS k(uid, at)
                           JOIN person AS p ON p.id = k.uid
                          WHERE k.uid <> (SELECT id FROM me)) AS n
     WHERE (g.type)::text = 'group' AND (SELECT id FROM me) = ANY (g.member_ids)
), room AS MATERIALIZED (
    SELECT o.*
      FROM (SELECT s.*, (SELECT l.created_at FROM live AS l WHERE l.room_code = s.room_code ORDER BY l.id DESC LIMIT 1) AS last_at
              FROM place AS s) AS o
     WHERE o.group_id IS NOT NULL OR o.tail <> '' OR o.peer_state = 'ready' OR o.last_at IS NOT NULL
), tally AS NOT MATERIALIZED (
    SELECT l.room_code, string_agg(l.word, E'\n' ORDER BY l.id) AS words
      FROM live AS l
     GROUP BY l.room_code
)
SELECT v.*
  FROM (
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
           CASE WHEN r.tail <> '' OR r.room_type = 'group' OR r.last_at IS NOT NULL THEN 'listed' ELSE 'hidden' END AS state,
           (CASE WHEN r.tail <> '' THEN '0'
                 WHEN r.last_at IS NOT NULL THEN '1' || to_char(4102444800000000 - (extract(epoch FROM r.last_at) * 1000000)::bigint, 'FM0000000000000000')
                 ELSE '2' || r.name END) COLLATE "C" AS position,
           CASE WHEN r.tail <> '' THEN '0'
                WHEN r.last_at IS NOT NULL THEN '1' || to_char(4102444800000000 - (extract(epoch FROM r.last_at) * 1000000)::bigint, 'FM0000000000000000')
                ELSE '2' || r.name END AS pick_position,
           NULL::bigint AS shelf_position,
           NULL::bigint AS pin_position,
           r.last_at,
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
           lower(normalize(r.name || E'\n' || r.member_names || E'\n' || COALESCE(w.words, ''), NFKC)) AS find_text,
           lower(normalize(r.name || E'\n' || r.member_names, NFKC)) AS seek_text,
           CASE r.peer_state WHEN 'deleted' THEN r.name || ' 的帳號已刪除，不能再傳訊息'
                             WHEN 'suspended' THEN r.name || ' 的帳號已停用，不能再傳訊息' ELSE '' END AS closed_text,
           '傳送訊息給 ' || r.name AS hint_text,
           message.most_members() AS most_members,
           COALESCE((SELECT max(m.id) FROM message.message AS m WHERE m.room_code = r.room_code)
                    || '-' || (SELECT count(*) FROM message.message AS m WHERE m.room_code = r.room_code AND (m.type)::text = 'delete'), '') AS mark,
           r.group_id,
           r.member_ids,
           COALESCE(w.words, '') AS words,
           NULL::timestamp with time zone AS created_at,
           NULL::timestamp with time zone AS updated_at
      FROM room AS r
      LEFT JOIN tally AS w ON w.room_code = r.room_code
    UNION ALL
    SELECT l.id,
           l.type,
           r.room_key,
           NULL,
           NULL,
           COALESCE(p.name, ''),
           '',
           left(COALESCE(p.name, ''), 1),
           NULL,
           '',
           '',
           CASE WHEN x.pinned_at IS NOT NULL THEN 'pinned' ELSE 'plain' END,
           to_char(l.id, 'FM0000000000000000') COLLATE "C",
           NULL,
           -l.id,
           -(extract(epoch FROM x.pinned_at) * 1000000)::bigint,
           NULL,
           l.account_id,
           l.account_id = (SELECT id FROM me),
           (to_char(l.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16),
           l.text,
           (l.name)::text,
           CASE WHEN l.size >= 1048576 THEN round(l.size / 1048576.0, 1)::text || ' MB'
                WHEN l.size >= 1024 THEN round(l.size / 1024.0)::text || ' KB'
                WHEN l.size IS NOT NULL THEN l.size::text || ' B' END,
           l.content_type,
           (SELECT c.content FROM message.message AS c WHERE c.id = l.id),
           l.width,
           l.height,
           CASE WHEN l.secret IS NOT NULL THEN public.pgp_sym_decrypt(l.secret, current_setting('app.service_key')) END,
           l.reply_id,
           (SELECT COALESCE(q.name, '') FROM message.message AS o LEFT JOIN person AS q ON q.id = o.account_id WHERE o.id = l.reply_id),
           (SELECT COALESCE((SELECT split_part(a.word, E'\n', 1) FROM live AS a WHERE a.id = o.id), '這則訊息已刪除') FROM message.message AS o WHERE o.id = l.reply_id),
           l.source_id IS NOT NULL,
           x.pinned_at,
           l.word,
           lower(normalize(COALESCE(l.word, ''), NFKC)),
           NULL,
           NULL,
           NULL,
           NULL,
           NULL,
           NULL,
           NULL,
           NULL,
           l.created_at,
           l.updated_at
      FROM room AS r
      JOIN live AS l ON l.room_code = r.room_code
      LEFT JOIN pinned AS x ON x.message_id = l.id
      LEFT JOIN person AS p ON p.id = l.account_id
  ) AS v;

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

COMMENT ON COLUMN message.vw_message.position IS '[room] 清單的順序，由小到大（照字碼比，不照語系）：跟自己第一，再來照最後一則的時刻新的在前，沒傳過的照名字。[text][photo][file][card] 在對話裡的先後，舊的在前。';

COMMENT ON COLUMN message.vw_message.pick_position IS '[room] 轉發、新訊息對話框的順序，由小到大（照資料庫的語系比）：跟自己第一，再來照最後一則的時刻新的在前，沒傳過的照名字。';

COMMENT ON COLUMN message.vw_message.shelf_position IS '[photo][file] 在「文件」那一欄的先後，新的在前。';

COMMENT ON COLUMN message.vw_message.pin_position IS '[text][photo][file][card] 在「釘選」那一欄的先後，後釘的在前；沒釘選的是空的。';

COMMENT ON COLUMN message.vw_message.last_at IS '[room] 最後一則的時刻；沒傳過是空的。';

COMMENT ON COLUMN message.vw_message.account_id IS '[text][photo][file][card] 傳的人的帳號編號。';

COMMENT ON COLUMN message.vw_message.mine IS '[text][photo][file][card] 是不是登入的那一位傳的（自己傳的才能修改、刪除）。';

COMMENT ON COLUMN message.vw_message.at_text IS '[text][photo][file][card] 傳的時間，公司設定的時區 YYYY-MM-DD HH:MM。';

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

COMMENT ON COLUMN message.vw_message.hint_text IS '[room] 還能傳訊息時打字框空的時候寫的字。';

COMMENT ON COLUMN message.vw_message.most_members IS '[room] 一個群組最多幾個人，自己算一個。';

COMMENT ON COLUMN message.vw_message.mark IS '[room] 對話的版本：最新一列的編號和刪掉幾則；有人傳、改、刪、釘選就換，畫面拿它判斷要不要重畫；沒有任何一列是空字串。';

COMMENT ON COLUMN message.vw_message.group_id IS '[room] 傳一則到這個對話時寫的群組（message 的 room_id）：群組是 group 那一列的編號，跟一個人的對話是空的。';

COMMENT ON COLUMN message.vw_message.member_ids IS '[room] 傳一則到這個對話時寫的看得到的人（message 的 member_ids）：跟一個人的對話是自己和對方由小到大（跟自己的只有自己），群組是群組裡的每一個人。';

COMMENT ON COLUMN message.vw_message.words IS '[room] 這個對話還沒刪的每一則拿來引用的字，舊的在前、一則接一則用換行接起來（原本的大小寫、全形半形）；搜尋時找出有那個字的那一行寫在清單的第二行；沒有訊息是空字串。';

COMMENT ON COLUMN message.vw_message.seek_text IS '[room] 找名字比對的字（半形、小寫）：名稱和群組裡每個人的名字；轉發、新訊息的對話框用。';

COMMENT ON COLUMN message.vw_message.created_at IS '[text][photo][file][card] 傳的時刻。';

COMMENT ON COLUMN message.vw_message.updated_at IS '[text][photo][file][card] 那一列最後一次改動的時刻。';

GRANT SELECT ON message.vw_message TO kunigo;

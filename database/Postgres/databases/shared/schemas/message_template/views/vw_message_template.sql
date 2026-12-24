-- 範本：每一種信、整封信的樣子現在用的和每一版，和信裡的圖
CREATE VIEW message_template.vw_message_template WITH (security_invoker = true) AS
WITH saved AS NOT MATERIALIZED (
    SELECT t.*,
           t.id = (SELECT max(n.id) FROM message_template.message_template AS n WHERE n.type = t.type AND n.code = t.code) AS is_current
      FROM message_template.message_template AS t
     WHERE t.type IN ('letter', 'style')
), look AS NOT MATERIALIZED (
    SELECT (SELECT s.style FROM message_template.message_template AS s WHERE s.type = 'style' AND s.code = 'common' ORDER BY s.id DESC LIMIT 1) AS common,
           (SELECT s.style FROM message_template.message_template AS s WHERE s.type = 'style' AND s.code = 'welcome' ORDER BY s.id DESC LIMIT 1) AS welcome
)
SELECT s.id,
       (s.type)::text AS type,
       (s.type)::text AS source,
       (s.code)::text AS code,
       (d.name)::text AS name,
       (d.note)::text AS note,
       d."position",
       (d.frame)::text AS frame,
       (d.needs)::text AS needs,
       CASE s.type WHEN 'letter' THEN message_template.fields_of(s.code) END AS fields,
       (s.title)::text AS title,
       (s.preview)::text AS preview,
       (s.heading)::text AS heading,
       s.blocks,
       s.style,
       CASE s.type WHEN 'letter' THEN message_template.compose(d.frame, s.heading, s.preview, s.blocks, k.common, k.welcome, d.fields, false) END AS html,
       CASE s.type WHEN 'letter' THEN jsonb_build_object('title', d.title, 'preview', d.preview, 'heading', d.heading, 'blocks', d.blocks) ELSE d.style END AS original,
       (s.title, s.preview, s.heading, s.blocks, s.style) IS DISTINCT FROM (d.title, d.preview, d.heading, d.blocks, d.style) AS is_changed,
       true AS is_current,
       NULL::bytea AS content,
       NULL::text AS content_type,
       NULL::integer AS width,
       NULL::integer AS height,
       NULL::text AS saver_text,
       NULL::text AS saved_text,
       s.type = 'letter' AND d.level IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(d.fields) AS f
                        WHERE NOT EXISTS (SELECT 1 FROM message_template.message_template AS b CROSS JOIN LATERAL jsonb_array_elements(b.fields) AS g
                                           WHERE b.type = 'blank' AND g ->> 'code' = f ->> 'code')) AS pickable,
       NULL::text AS letter_code
  FROM saved AS s
  JOIN message_template.message_template AS d ON d.type = s.type AND d.code = s.code AND d.is_default
 CROSS JOIN look AS k
 WHERE s.is_current
UNION ALL
SELECT s.id, 'version', (s.type)::text, (s.code)::text, NULL, NULL, NULL, NULL, NULL, NULL,
       (s.title)::text, (s.preview)::text, (s.heading)::text, s.blocks, s.style, NULL, NULL, NULL, s.is_current, NULL, NULL, NULL, NULL,
       CASE WHEN o.is_builtin THEN 'Kunigo 原本的' ELSE principal.names_of(ARRAY[(s.saver_no)::text]) END,
       CASE WHEN o.is_builtin THEN '' ELSE to_char(s.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') END,
       NULL,
       (l.code)::text
  FROM saved AS s
  JOIN message_template.message_template AS l ON l.type = 'letter' AND l.is_default AND s.code = CASE s.type WHEN 'style' THEN l.frame ELSE l.code END
 CROSS JOIN LATERAL (SELECT s.is_default AND s.code NOT LIKE 'own-%' AS is_builtin) AS o
UNION ALL
SELECT i.id, 'image', 'image', (i.code)::text, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, true,
       i.content, (i.content_type)::text, i.width, i.height, NULL, NULL, NULL, NULL
  FROM message_template.message_template AS i
 WHERE i.type = 'image';

COMMENT ON VIEW message_template.vw_message_template IS '信件範本，以 type 分辨：letter 一種信現在用的；style 整封信的樣子現在用的；version 每儲存一次的一版；image 信裡的圖。';

COMMENT ON COLUMN message_template.vw_message_template.id IS '[每一種] 編號；version 是那一版的編號，越大越新。';

COMMENT ON COLUMN message_template.vw_message_template.type IS 'letter＝一種信；style＝整封信的樣子；version＝存過的一版；image＝信裡的圖。';

COMMENT ON COLUMN message_template.vw_message_template.source IS '[version] 是 letter 還是 style 的一版；其他的跟 type 一樣。';

COMMENT ON COLUMN message_template.vw_message_template.code IS '[letter] 哪一種信，例 account_welcome；[style] common、welcome；[version] 哪一種信、哪一份樣子；[image] 圖的名字，信裡寫 cid:<code>。';

COMMENT ON COLUMN message_template.vw_message_template.name IS '[letter] 這一種信叫什麼。';

COMMENT ON COLUMN message_template.vw_message_template.note IS '[letter] 什麼時候寄。';

COMMENT ON COLUMN message_template.vw_message_template."position" IS '[letter] 清單上排第幾。';

COMMENT ON COLUMN message_template.vw_message_template.frame IS '[letter] 用哪一份樣子：common、welcome。';

COMMENT ON COLUMN message_template.vw_message_template.needs IS '[letter] 一定要有的連結：setup、not_me；沒有的是空的。';

COMMENT ON COLUMN message_template.vw_message_template.fields IS '[letter] 能插入的值，一個一項：code、name、sample、mono、mail。';

COMMENT ON COLUMN message_template.vw_message_template.title IS '[letter][version] 主旨，值寫成 {{{代號}}}。';

COMMENT ON COLUMN message_template.vw_message_template.preview IS '[letter][version] 收件匣裡主旨後面那一段。';

COMMENT ON COLUMN message_template.vw_message_template.heading IS '[letter][version] 信最上面的標題。';

COMMENT ON COLUMN message_template.vw_message_template.blocks IS '[letter][version] 信的內容，一塊一項。';

COMMENT ON COLUMN message_template.vw_message_template.style IS '[style][version] 整封信的樣子。';

COMMENT ON COLUMN message_template.vw_message_template.html IS '[letter] 組好的一封，值留成 {{{代號}}}，圖寫成 cid:<code>；排信的時候照抄。';

COMMENT ON COLUMN message_template.vw_message_template.original IS '[letter][style] 第一版，「改回預設」換成它：Kunigo 帶的是 Kunigo 原本的，自己加的信是新增時的；letter 是 {title, preview, heading, blocks}，style 是那一份樣子。';

COMMENT ON COLUMN message_template.vw_message_template.is_changed IS '[letter][style] 跟第一版不一樣。';

COMMENT ON COLUMN message_template.vw_message_template.is_current IS '[version] 現在用的那一版；其他種類都是真的。';

COMMENT ON COLUMN message_template.vw_message_template.content IS '[image] 圖檔。';

COMMENT ON COLUMN message_template.vw_message_template.content_type IS '[image] 圖檔的格式，例 image/png。';

COMMENT ON COLUMN message_template.vw_message_template.width IS '[image] 圖有多寬（像素）。';

COMMENT ON COLUMN message_template.vw_message_template.height IS '[image] 圖有多高（像素）。';

COMMENT ON COLUMN message_template.vw_message_template.saver_text IS '[version] 誰存的；Kunigo 帶的第一版寫「Kunigo 原本的」。';

COMMENT ON COLUMN message_template.vw_message_template.saved_text IS '[version] 什麼時候存的，照公司的時區；Kunigo 帶的第一版是空的。';

COMMENT ON COLUMN message_template.vw_message_template.pickable IS '[letter] 偵測規則選得到的信：是安全信，要的值規則都給得出來（姓名、裝置、時間、IP、地點、次數）；選單照 position 排，寫 name，存 code。';

COMMENT ON COLUMN message_template.vw_message_template.letter_code IS '[version] 列在哪一種信的版本裡：那一種信自己的每一版，和它用的那一份樣子的每一版（用同一份樣子的信都列）。';

GRANT SELECT ON message_template.vw_message_template TO kunigo, mailjob, edgejob;

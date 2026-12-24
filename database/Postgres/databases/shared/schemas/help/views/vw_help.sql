-- 使用說明：登入那一位看得到的文件目錄，和每一篇文章的內容、上一篇、下一篇
CREATE VIEW help.vw_help WITH (security_invoker = true) AS
 WITH able AS MATERIALIZED (
         SELECT DISTINCT a.code
           FROM asset_registry.vw_asset_registry a
          WHERE a.granted
        ), visible AS (
         SELECT h.*
           FROM help.help h
          WHERE h.type = 'article' AND (h.asset_code IS NULL OR h.asset_code IN (SELECT b.code FROM able b))
        ), listed AS (
         SELECT a.code, a.title, a.body, p.code AS parent_code, p.title AS parent_title, g.code AS group_code, g.title AS group_title,
            row_number() OVER w AS seat,
            lag(a.code) OVER w AS previous_code, lag(a.title) OVER w AS previous_title,
            lead(a.code) OVER w AS next_code, lead(a.title) OVER w AS next_title
           FROM visible a
             LEFT JOIN visible p ON p.code = a.parent_code
             JOIN help.help g ON g.type = 'group' AND g.code = COALESCE(p.parent_code, a.parent_code)
         WINDOW w AS (ORDER BY g.sort_order, g.id, COALESCE(p.sort_order, a.sort_order), COALESCE(p.id, a.id), (p.id IS NOT NULL), a.sort_order, a.id)
        ), part AS (
         SELECT s.id, s.code, s.title, s.sort_order, l.code AS article_code, l.seat AS article_seat
           FROM help.help s
             JOIN listed l ON l.code = s.parent_code
          WHERE s.type = 'section'
        ), line AS (
         SELECT 'group'::character varying AS type, l.group_code AS code, NULL::character varying AS parent_code, l.group_code, l.group_title AS title, NULL::text AS body,
            NULL::text[] AS items, NULL::integer AS column_count, NULL::character varying AS article_code, NULL::character varying AS anchor,
            NULL::character varying AS group_title, NULL::character varying AS parent_title,
            NULL::character varying AS previous_code, NULL::character varying AS previous_title, NULL::character varying AS next_code, NULL::character varying AS next_title,
            NULL::boolean AS is_first, ARRAY[0, min(l.seat)] AS path
           FROM listed l
          GROUP BY l.group_code, l.group_title
        UNION ALL
         SELECT 'article', l.code, l.parent_code, l.group_code, l.title, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, ARRAY[1, l.seat]
           FROM listed l
        UNION ALL
         SELECT 'page', l.code, l.parent_code, l.group_code, l.title, l.body, NULL, NULL, l.code, NULL, l.group_title, l.parent_title,
            l.previous_code, l.previous_title, l.next_code, l.next_title, (l.seat = 1), ARRAY[2, l.seat]
           FROM listed l
        UNION ALL
         SELECT 'section', s.code, s.article_code, NULL, s.title, NULL, NULL, NULL, s.article_code, regexp_replace(s.code, '^.*\.', ''), NULL, NULL, NULL, NULL, NULL, NULL,
            (s.article_seat = 1), ARRAY[3, s.article_seat, s.sort_order, s.id]
           FROM part s
        UNION ALL
         SELECT b.type, NULL, s.code, NULL, NULL, b.body, b.items, b.column_count, s.article_code, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
            (s.article_seat = 1), ARRAY[4, s.article_seat, s.sort_order, s.id, b.sort_order, b.id]
           FROM part s
             JOIN help.help b ON b.parent_code = s.code
        )
 SELECT n.type,
    n.code,
    n.parent_code,
    n.group_code,
    n.title,
    n.body,
    n.items,
    n.column_count,
    n.article_code,
    n.anchor::character varying AS anchor,
    n.group_title,
    n.parent_title,
    n.previous_code,
    n.previous_title,
    n.next_code,
    n.next_title,
    n.is_first,
    (row_number() OVER (ORDER BY n.path))::integer AS seat
   FROM line n
  ORDER BY seat;

COMMENT ON VIEW help.vw_help IS '使用說明：文件目錄是登入那一位看得到的分組和文章；page 和一節一節的內容是每一篇看得到的文章，照 article_code 拿一篇。';

COMMENT ON COLUMN help.vw_help.type IS 'group＝文件目錄的一組；article＝文件目錄的一篇；page＝打開的那一篇；section＝那一篇的一節；p、note、steps、list、table＝一節裡的一塊內容。';

COMMENT ON COLUMN help.vw_help.code IS '[group][article][page][section] 代碼；一節裡的內容是空的。';

COMMENT ON COLUMN help.vw_help.parent_code IS '[article][page] 在文件目錄上掛在哪一篇底下，直接在分組底下是空的；[section] 屬於哪一篇；一節裡的內容是屬於哪一節。';

COMMENT ON COLUMN help.vw_help.group_code IS '[group][article][page] 在哪一組。';

COMMENT ON COLUMN help.vw_help.title IS '[group][article][page][section] 標題。';

COMMENT ON COLUMN help.vw_help.body IS '[page] 說這個功能做什麼的那一段；[p][note] 那一段字。';

COMMENT ON COLUMN help.vw_help.items IS '[steps][list] 每一項；[table] 每一格，一列一列接著放，第一列是標題。';

COMMENT ON COLUMN help.vw_help.column_count IS '[table] 一列有幾格。';

COMMENT ON COLUMN help.vw_help.article_code IS '[page][section] 和一節裡的內容：屬於哪一篇；文件目錄的是空的。';

COMMENT ON COLUMN help.vw_help.anchor IS '[section] 這一節的代號，網址 # 後面那一段。';

COMMENT ON COLUMN help.vw_help.group_title IS '[page] 所在那一組的標題。';

COMMENT ON COLUMN help.vw_help.parent_title IS '[page] 掛在哪一篇底下，那一篇的標題；直接在分組底下是空的。';

COMMENT ON COLUMN help.vw_help.previous_code IS '[page] 上一篇的代碼；第一篇是空的。';

COMMENT ON COLUMN help.vw_help.previous_title IS '[page] 上一篇的標題。';

COMMENT ON COLUMN help.vw_help.next_code IS '[page] 下一篇的代碼；最後一篇是空的。';

COMMENT ON COLUMN help.vw_help.next_title IS '[page] 下一篇的標題。';

COMMENT ON COLUMN help.vw_help.is_first IS '[page][section] 和一節裡的內容：是不是他看得到的第一篇。';

COMMENT ON COLUMN help.vw_help.seat IS '[每一種] 順序。';

GRANT SELECT ON help.vw_help TO kunigo;

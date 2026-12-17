-- 授權：每一個啟用中的人，對目錄裡每一項啟用中的資產各一列，帶著那一項在側欄怎麼畫（名稱、圖示、排序、上一層），寫明他有沒有授權；
-- 另外每一支控制器一列，給沒登記在目錄的網址比對。側欄、指令面板、首頁、擋網址（can_enter）、拿掉畫面元素、擋 MCP 工具讀的都是這一支。
-- 畫面的按鈕（component）跟著畫面給；角色不能按的按鈕，asset_codes 裡有一個前面加「-」的按鈕代碼；有那個畫面的每一個來源都不能按，才是不能按。
-- 授權落在他自己、他持的角色、角色所屬的組織與它往上的每一層，都算他的；給一項就是給它和它底下的全部，它往上的每一層也跟著看得到（側欄才走得到它）。
CREATE VIEW asset_registry.vw_grant WITH (security_invoker = true) AS
 WITH RECURSIVE entry AS (
         -- 登記的每一項；按鈕照畫面的網址找到它的畫面，代碼是畫面的代碼加「.」加按鈕的代號
         SELECT e.id, e.type, (e.code)::text AS code, e.title, e.url, (e.parent_code)::text AS parent_code, e.icon, e.sort_order, e.short_title, e.is_pinned, e.is_active, e.is_public,
            NULL::integer AS page_id
           FROM asset_registry.asset_registry e
          WHERE ((e.type)::text <> 'component'::text)
        UNION ALL
         SELECT e.id, e.type, ((g.code)::text || '.'::text) || lower(split_part((e.url)::text, '.'::text, 2)), e.title, e.url, (g.code)::text, e.icon, e.sort_order, e.short_title, e.is_pinned, e.is_active, e.is_public,
            g.id
           FROM (asset_registry.asset_registry e
             JOIN asset_registry.asset_registry g ON ((((g.type)::text = 'page'::text) AND ((g.url)::text = split_part((e.url)::text, '.'::text, 1)))))
          WHERE ((e.type)::text = 'component'::text)
        ), asset AS (
         SELECT a.type,
            a.code,
            a.title,
            a.url,
            a.parent_code,
            a.icon,
            a.sort_order,
            a.short_title,
            a.is_pinned,
            a.is_public
           FROM entry a
          WHERE (a.is_active AND (a.code IS NOT NULL))
        ), tree AS (
         SELECT a.code,
            a.code AS module_code,
            ARRAY[a.sort_order] AS path
           FROM asset a
          WHERE (a.parent_code IS NULL)
        UNION ALL
         SELECT a.code,
            t.module_code,
            (t.path || a.sort_order)
           FROM (tree t
             JOIN asset a ON (((a.parent_code)::text = (t.code)::text)))
        ), person AS (
         SELECT u.id AS account_id,
            u.employee_no,
            u.parent_nos
           FROM principal.principal u
          WHERE (((u.type)::text = 'user'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(u.employee_no)::text]))))
        UNION ALL
         SELECT 0,
            NULL::character varying,
            ARRAY[]::character varying[] AS "array"
        ), held AS (
         SELECT p.account_id,
            r.employee_no,
            r.parent_nos
           FROM ((person p
             CROSS JOIN LATERAL unnest(p.parent_nos) h(no))
             JOIN principal.principal r ON ((((r.employee_no)::text = h.no) AND ((r.type)::text = 'role'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(r.employee_no)::text]))))))
        ), holder AS (
         SELECT p.account_id,
            p.employee_no AS no
           FROM person p
        UNION
         SELECT h.account_id,
            h.employee_no
           FROM held h
        UNION
         SELECT h.account_id,
            o.no
           FROM (held h
             CROSS JOIN LATERAL unnest(h.parent_nos) o(no))
        UNION
         SELECT h.account_id,
            g.no
           FROM ((holder h
             JOIN principal.principal o ON ((((o.employee_no)::text = (h.no)::text) AND ((o.type)::text = 'organization'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(o.employee_no)::text]))))))
             CROSS JOIN LATERAL unnest(o.parent_nos) g(no))
        ), barred AS (
         -- 不能按的按鈕：哪一個來源、哪一顆
         SELECT (s.employee_no)::text AS no,
            substr(b.code, 2) AS code
           FROM (principal.principal s
             CROSS JOIN LATERAL unnest(s.asset_codes) b(code))
          WHERE (b.code ~~ '-%'::text)
        ), given AS (
         SELECT h.account_id,
            (h.no)::text AS no,
            g.code
           FROM ((holder h
             JOIN principal.principal s ON ((((s.employee_no)::text = (h.no)::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(s.employee_no)::text]))))))
             CROSS JOIN LATERAL unnest(s.asset_codes) g(code))
        UNION
         SELECT p.account_id,
            NULL::text,
            a.code
           FROM (person p
             CROSS JOIN asset a)
          WHERE a.is_public
        ), covered AS (
         -- 記著是哪一個來源給的：按鈕要看那一個來源能不能按
         SELECT g.account_id,
            g.no,
            a.code
           FROM (given g
             JOIN asset a ON (((a.code)::text = g.code)))
        UNION
         SELECT c.account_id,
            c.no,
            a.code
           FROM (covered c
             JOIN asset a ON (((a.parent_code)::text = (c.code)::text)))
          WHERE (NOT (EXISTS ( SELECT 1 FROM barred b WHERE ((b.no = c.no) AND (b.code = a.code)))))
        ), reach AS (
         SELECT c.account_id,
            c.code
           FROM covered c
        UNION
         SELECT r.account_id,
            a.parent_code
           FROM (reach r
             JOIN asset a ON ((((a.code)::text = (r.code)::text) AND (a.parent_code IS NOT NULL))))
        ), whole AS (
         SELECT e.id, e.type, e.code, 0 AS depth, e.is_active AS is_shown, ARRAY[COALESCE(e.sort_order, 0), e.id] AS path
           FROM entry e
          WHERE ((e.type)::text = 'module'::text) AND (e.parent_code IS NULL)
        UNION ALL
         SELECT e.id, e.type, e.code, (t.depth + 1), (e.is_active AND t.is_shown), (t.path || ARRAY[COALESCE(e.sort_order, 0), e.id])
           FROM (whole t
             JOIN entry e ON (((e.page_id = t.id)
                     OR ((e.parent_code = t.code) AND ((e.type)::text = ANY (ARRAY['group'::text, 'page'::text])) AND ((t.type)::text = ANY (ARRAY['module'::text, 'group'::text]))))))
        ), listed AS (
         -- 目錄管理要的順序和數量先在這裡算好：下面那一段不能有視窗函式，不然照帳號查的條件推不進每一段，會把每個人都算一遍
         SELECT w.id, e.page_id, w.depth, w.is_shown, w.path,
            (row_number() OVER (ORDER BY w.path))::integer AS seat,
            ((count(*) FILTER (WHERE ((w.type)::text = ANY (ARRAY['module'::text, 'group'::text]))) OVER ()))::integer AS folder_total,
            ((count(*) FILTER (WHERE ((w.type)::text = 'page'::text)) OVER ()))::integer AS page_total,
            -- 在同一層（同一個上一層）裡排第幾個、這一層有幾個
            (row_number() OVER (PARTITION BY e.parent_code, e.page_id ORDER BY w.path))::integer AS place,
            (count(*) OVER (PARTITION BY e.parent_code, e.page_id))::integer AS place_total
           FROM (whole w
             JOIN entry e ON (((e.id = w.id) AND (e.code IS NOT DISTINCT FROM w.code))))
        ), pages AS (
         SELECT w.path FROM whole w WHERE ((w.type)::text = 'page'::text)
        ), parts AS (
         SELECT e.page_id, (count(*))::integer AS total
           FROM entry e
          WHERE (e.page_id IS NOT NULL)
          GROUP BY e.page_id
        )
 SELECT 'asset'::character varying AS type,
    p.account_id,
    (a.type)::character varying AS asset_type,
    (a.code)::character varying AS code,
    (a.title)::character varying AS title,
    (a.url)::character varying AS url,
    (split_part((a.url)::text, '/'::text, 1))::character varying AS controller,
    (NULLIF(split_part((a.url)::text, '/'::text, 2), ''::text))::character varying AS action,
    (a.parent_code)::character varying AS parent_code,
    (a.icon)::character varying AS icon,
    a.sort_order,
    (a.short_title)::character varying AS short_title,
    a.is_pinned,
    (t.module_code)::character varying AS module_code,
    (row_number() OVER (PARTITION BY p.account_id ORDER BY t.path, a.code))::integer AS seat,
    x.granted,
    (EXISTS ( SELECT 1
           FROM given g
          WHERE ((g.account_id = p.account_id) AND (g.code = (a.code)::text)))) AS given,
    -- 列在功能選單、快速搜尋：看得到，而且不是端點、按鈕
    (x.granted AND (a.type)::text <> ALL (ARRAY['endpoint'::text, 'component'::text])) AS in_menu,
    -- 首頁：照目錄順序，他看得到的第一頁
    ((a.type)::text = 'page'::text AND x.granted AND NOT (EXISTS ( SELECT 1
           FROM (asset b
             JOIN tree tb ON (((tb.code)::text = (b.code)::text)))
          WHERE ((b.type)::text = 'page'::text) AND (tb.path, b.code) < (t.path, a.code)
            AND (EXISTS ( SELECT 1 FROM reach r WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (b.code)::text)))))))  AS is_home,
    NULL::integer AS asset_id,
    NULL::boolean AS is_active,
    NULL::boolean AS is_shown,
    NULL::integer AS depth,
    NULL::integer AS page_count,
    NULL::integer AS part_count,
    NULL::integer AS folder_total,
    NULL::integer AS page_total,
    NULL::integer AS place,
    NULL::integer AS place_total,
    NULL::boolean AS is_public
   FROM (((person p
     CROSS JOIN asset a)
     LEFT JOIN tree t ON (((t.code)::text = (a.code)::text)))
     CROSS JOIN LATERAL ( SELECT (EXISTS ( SELECT 1
                   FROM reach r
                  WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (a.code)::text)))) AS granted) x)
UNION ALL
 SELECT 'controller'::character varying AS type,
    p.account_id,
    NULL::character varying AS asset_type,
    NULL::character varying AS code,
    NULL::character varying AS title,
    (split_part((a.url)::text, '/'::text, 1))::character varying AS url,
    NULL::character varying AS controller,
    NULL::character varying AS action,
    NULL::character varying AS parent_code,
    NULL::character varying AS icon,
    NULL::integer AS sort_order,
    NULL::character varying AS short_title,
    NULL::boolean AS is_pinned,
    NULL::character varying AS module_code,
    NULL::integer AS seat,
    bool_or((EXISTS ( SELECT 1
           FROM reach r
          WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (a.code)::text))))) AS granted,
    false AS given,
    false AS in_menu,
    false AS is_home,
    NULL::integer AS asset_id,
    NULL::boolean AS is_active,
    NULL::boolean AS is_shown,
    NULL::integer AS depth,
    NULL::integer AS page_count,
    NULL::integer AS part_count,
    NULL::integer AS folder_total,
    NULL::integer AS page_total,
    NULL::integer AS place,
    NULL::integer AS place_total,
    NULL::boolean AS is_public
   FROM (person p
     CROSS JOIN asset a)
  WHERE ((a.type)::text = 'page'::text)
  GROUP BY p.account_id, (split_part((a.url)::text, '/'::text, 1))
UNION ALL
 -- 畫面用到的另一支控制器：照那個畫面的那一項
 SELECT 'controller'::character varying,
    p.account_id,
    NULL::character varying, NULL::character varying, NULL::character varying,
    (split_part((a.url)::text, '.'::text, 2))::character varying,
    NULL::character varying, NULL::character varying, NULL::character varying, NULL::character varying, NULL::integer, NULL::character varying, NULL::boolean, NULL::character varying, NULL::integer,
    (EXISTS ( SELECT 1
           FROM reach r
          WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (a.code)::text)))),
    false, false, false,
    NULL::integer, NULL::boolean, NULL::boolean, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::boolean
   FROM (person p
     CROSS JOIN asset a)
  WHERE (((a.type)::text = 'component'::text) AND (split_part((a.url)::text, '.'::text, 2) ~ '^[A-Z]'::text))
UNION ALL
 SELECT 'catalog'::character varying AS type,
    NULL::integer AS account_id,
    (a.type)::character varying AS asset_type,
    (a.code)::character varying AS code,
    (a.title)::character varying AS title,
    (a.url)::character varying AS url,
    (NULLIF(split_part((a.url)::text, '/'::text, 1), ''::text))::character varying AS controller,
    (NULLIF(split_part((a.url)::text, '/'::text, 2), ''::text))::character varying AS action,
    (a.parent_code)::character varying AS parent_code,
    (a.icon)::character varying AS icon,
    a.sort_order,
    (a.short_title)::character varying AS short_title,
    a.is_pinned,
    NULL::character varying AS module_code,
    t.seat,
    NULL::boolean AS granted,
    false AS given,
    false AS in_menu,
    false AS is_home,
    a.id AS asset_id,
    a.is_active,
    t.is_shown,
    t.depth,
    -- 目錄底下（每一層）有幾個畫面
    (CASE WHEN ((a.type)::text = ANY (ARRAY['module'::text, 'group'::text])) THEN ( SELECT (count(*))::integer
           FROM pages d
          WHERE (d.path[1:cardinality(t.path)] = t.path)) END) AS page_count,
    -- 畫面上有幾顆按鈕
    (CASE WHEN ((a.type)::text = 'page'::text) THEN COALESCE(n.total, 0) END) AS part_count,
    t.folder_total,
    t.page_total,
    t.place,
    t.place_total,
    a.is_public
   FROM ((listed t
     JOIN entry a ON (((a.id = t.id) AND (a.page_id IS NOT DISTINCT FROM t.page_id))))
     LEFT JOIN parts n ON ((n.page_id = a.id)))
  ORDER BY 2, 1, 15, 6;

COMMENT ON VIEW asset_registry.vw_grant IS '授權：asset 是每一個人對目錄裡每一項啟用中資產有沒有授權，連同那一項在側欄怎麼畫；controller 是每一個人對每一支控制器有沒有任何一頁看得到。授權取自 principal.asset_codes：給他自己、他的角色、角色所屬的組織與往上每一層的都算，給一項就是給它和它底下的全部，它往上的每一層也看得到。公開資產（is_public）每一個人都有；未登入的人以帳號編號 0 列出，只有公開資產。';

COMMENT ON COLUMN asset_registry.vw_grant.type IS 'asset＝目錄裡的一項；controller＝一支控制器（給沒登記在目錄的網址比對）；catalog＝目錄管理的一列：每一個模組、群組、頁、按鈕，含停用的，跟人無關。';

COMMENT ON COLUMN asset_registry.vw_grant.account_id IS '那個人的識別碼，查詢照登入的那一位比對；未登入是 0。';

COMMENT ON COLUMN asset_registry.vw_grant.asset_type IS '[asset] 資產的種類：module、group、page、component、endpoint、tool。';

COMMENT ON COLUMN asset_registry.vw_grant.code IS '[asset][catalog] 資產代碼；[component] 是畫面的代碼加「.」加按鈕的代號；畫面上標 data-asset 的元素照它比對。';

COMMENT ON COLUMN asset_registry.vw_grant.title IS '[asset] 名稱：側欄、指令面板、分頁上寫的字。';

COMMENT ON COLUMN asset_registry.vw_grant.url IS '[asset] 頁的「控制器/動作」、按鈕的「控制器/動作.代號」、工具的名稱；[controller] 控制器的名稱。';

COMMENT ON COLUMN asset_registry.vw_grant.controller IS '[asset] url 的控制器那一段；沒有網址的是空的。';

COMMENT ON COLUMN asset_registry.vw_grant.action IS '[asset] url 的動作那一段。';

COMMENT ON COLUMN asset_registry.vw_grant.parent_code IS '[asset] 上一層的代碼；模組是空的。';

COMMENT ON COLUMN asset_registry.vw_grant.module_code IS '[asset] 這一項屬於哪個模組；模組是自己；上一層停用的（例如停用的頁底下的元件）是空的。';

COMMENT ON COLUMN asset_registry.vw_grant.seat IS '[asset][catalog] 整份目錄的順序：先照模組，再照群組、頁的 sort_order；首頁轉到他看得到的第一頁照它。';

COMMENT ON COLUMN asset_registry.vw_grant.granted IS '[asset] 他看不看得到這一項：授權蓋得到，或是蓋得到的那一項往上的一層；[component] 是他按不按得到；[controller] 這支控制器底下有沒有任何一頁他看得到。';

COMMENT ON COLUMN asset_registry.vw_grant.in_menu IS '[asset] 列在功能選單、快速搜尋：他看得到，而且不是端點（登入頁這類）、按鈕；照 seat 的順序。';

COMMENT ON COLUMN asset_registry.vw_grant.is_home IS '[asset] 他的首頁：照目錄順序他看得到的第一頁；首頁網址轉到這一頁；一頁都沒有時，登入了轉到只有外框的首頁，沒登入轉登入頁。';

COMMENT ON COLUMN asset_registry.vw_grant.given IS '[asset] 這一項是不是直接給到他、他的角色、角色所屬組織或往上某一層（角色面板列出的授權）。';

COMMENT ON COLUMN asset_registry.vw_grant.asset_id IS '[catalog] 資產的編號（asset_registry 的 id）；還沒填權限 ID 的畫面靠它認。';

COMMENT ON COLUMN asset_registry.vw_grant.is_active IS '[catalog] 這一項自己開著「顯示」。';

COMMENT ON COLUMN asset_registry.vw_grant.is_shown IS '[catalog] 這一項和往上每一層都開著「顯示」，功能選單上才看得到。';

COMMENT ON COLUMN asset_registry.vw_grant.depth IS '[catalog] 第幾層：模組是 0，往下一層加 1。';

COMMENT ON COLUMN asset_registry.vw_grant.page_count IS '[catalog] 模組、群組底下每一層加起來有幾頁；其他種類是空的。';

COMMENT ON COLUMN asset_registry.vw_grant.part_count IS '[catalog] 頁上有幾顆按鈕；其他種類是空的。';

COMMENT ON COLUMN asset_registry.vw_grant.folder_total IS '[catalog] 整份目錄有幾個模組和群組。';

COMMENT ON COLUMN asset_registry.vw_grant.page_total IS '[catalog] 整份目錄有幾頁。';

COMMENT ON COLUMN asset_registry.vw_grant.place IS '[catalog] 在同一層（同一個上一層底下）排第幾個，從 1 開始；模組在模組之間排。';

COMMENT ON COLUMN asset_registry.vw_grant.place_total IS '[catalog] 同一層有幾個。';

COMMENT ON COLUMN asset_registry.vw_grant.is_public IS '[catalog] 不用登入也進得去。';

GRANT SELECT ON asset_registry.vw_grant TO kunigo;

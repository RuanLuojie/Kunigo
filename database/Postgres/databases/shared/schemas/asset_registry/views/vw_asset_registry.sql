-- 授權：登入那一位對每一項功能有沒有授權、在功能選單怎麼畫、他的首頁，和目錄管理的每一項
CREATE VIEW asset_registry.vw_asset_registry WITH (security_invoker = true) AS
 WITH RECURSIVE entry AS (
         SELECT e.* FROM asset_registry.entry() e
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
         SELECT u.account_id
           FROM principal.people_in() u
          WHERE (u.account_id = (NULLIF(current_setting('app.account_id'::text, true), ''::text))::integer)
        UNION ALL
         SELECT 0
          WHERE (NULLIF(current_setting('app.account_id'::text, true), ''::text) IS NULL)
        ), reach AS MATERIALIZED (
         SELECT p.account_id, g.code, g.is_given
           FROM person p
             CROSS JOIN LATERAL asset_registry.granted_to(p.account_id) g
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
         SELECT w.id, e.page_id, w.depth, w.is_shown, w.path,
            (row_number() OVER (ORDER BY w.path))::integer AS seat,
            ((count(*) FILTER (WHERE ((w.type)::text = ANY (ARRAY['module'::text, 'group'::text]))) OVER ()))::integer AS folder_total,
            ((count(*) FILTER (WHERE ((w.type)::text = 'page'::text)) OVER ()))::integer AS page_total,
            (row_number() OVER (PARTITION BY e.parent_code, e.page_id ORDER BY w.path))::integer AS place,
            (count(*) OVER (PARTITION BY e.parent_code, e.page_id))::integer AS place_total,
            (lag(e.sort_order, 1, e.sort_order) OVER (PARTITION BY e.parent_code, e.page_id ORDER BY w.path)) AS up_order,
            (lead((e.sort_order + 1), 1, e.sort_order) OVER (PARTITION BY e.parent_code, e.page_id ORDER BY w.path)) AS down_order
           FROM (whole w
             JOIN entry e ON (((e.id = w.id) AND (e.code IS NOT DISTINCT FROM w.code))))
        ), pages AS (
         SELECT w.path FROM whole w WHERE ((w.type)::text = 'page'::text)
        ), parts AS (
         SELECT e.page_id, (count(*))::integer AS total
           FROM (entry e
             JOIN entry g ON ((g.id = e.page_id) AND (g.page_id IS NULL)))
          WHERE (e.page_id IS NOT NULL)
          GROUP BY e.page_id
        ), cat AS (
         SELECT a.id, a.type, a.code, a.title, a.url, a.parent_code, a.sort_order
           FROM (listed t
             JOIN entry a ON (((a.id = t.id) AND (a.page_id IS NULL))))
          WHERE ((a.type)::text <> 'component'::text)
        ), branch AS (
         SELECT c.id AS root_id, c.id, c.type, c.code, 0 AS hop
           FROM cat c
        UNION ALL
         SELECT b.root_id, c.id, c.type, c.code, (b.hop + 1)
           FROM (branch b
             JOIN cat c ON ((((b.type)::text = ANY (ARRAY['module'::text, 'group'::text])) AND (c.parent_code = b.code) AND ((c.type)::text = ANY (ARRAY['group'::text, 'page'::text])))))
          WHERE (b.hop < 20)
        ), guard AS (
         SELECT c.id, c.parent_code, 0 AS hop
           FROM cat c
          WHERE ((c.url)::text = ANY (ARRAY['Catalog/Index'::text, 'Org/Roles'::text]))
        UNION ALL
         SELECT c.id, c.parent_code, (g.hop + 1)
           FROM (guard g
             JOIN cat c ON (((c.code = g.parent_code) AND ((c.type)::text = ANY (ARRAY['module'::text, 'group'::text])))))
          WHERE (g.hop < 20)
        ), held AS MATERIALIZED (
         SELECT g.role_no, g.role_name, g.hop, g.holder_name, g.code FROM principal.role_grants() g
        ), spread AS (
         SELECT h.role_no, h.hop, h.holder_name, h.code AS origin, h.code
           FROM held h
          WHERE (h.code !~~ '-%'::text)
        UNION
         SELECT s.role_no, s.hop, s.holder_name, s.origin, c.code
           FROM (spread s
             JOIN cat c ON ((c.parent_code = s.code)))
          WHERE (NOT (EXISTS ( SELECT 1
                   FROM held b
                  WHERE ((b.role_no = s.role_no) AND (b.hop = s.hop) AND (b.code = ('-'::text || c.code))))))
        ), holder AS (
         SELECT DISTINCT ON (s.role_no, s.code) s.role_no, s.code,
            ((s.hop = 0) AND (s.origin = s.code)) AS given,
            (CASE WHEN ((s.hop = 0) AND (s.origin = s.code)) THEN NULL
                  ELSE concat_ws('的'::text, ('部門「'::text || NULLIF(s.holder_name, CASE WHEN (s.hop = 0) THEN s.holder_name END)) || '」'::text,
                                 CASE WHEN (s.origin <> s.code) THEN (('目錄「'::text || (o.title)::text) || '」'::text) END) END) AS source
           FROM (spread s
             LEFT JOIN cat o ON ((o.code = s.origin)))
          ORDER BY s.role_no, s.code, ((s.hop = 0) AND (s.origin = s.code)), s.hop, s.origin
        )
 SELECT s.* FROM (SELECT 'asset'::character varying AS type,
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
           FROM reach g
          WHERE (g.is_given AND (g.account_id = p.account_id) AND (g.code = (a.code)::text)))) AS given,
    (x.granted AND (a.type)::text <> ALL (ARRAY['endpoint'::text, 'component'::text])) AS in_menu,
    NULL::integer AS asset_id,
    NULL::boolean AS is_active,
    NULL::boolean AS is_shown,
    (CASE WHEN (a.parent_code IS NULL) THEN 0 WHEN ((a.parent_code)::text = (t.module_code)::text) THEN 1 ELSE 2 END) AS depth,
    NULL::integer AS page_count,
    NULL::integer AS part_count,
    NULL::integer AS folder_total,
    NULL::integer AS page_total,
    NULL::integer AS place,
    NULL::integer AS place_total,
    NULL::boolean AS is_public,
    (CASE WHEN ((a.type)::text = 'component'::text) THEN split_part((a.url)::text, '.'::text, 1) END)::character varying AS page_url,
    (CASE WHEN ((a.type)::text = 'component'::text) THEN split_part((a.url)::text, '.'::text, 2) END)::character varying AS part,
    NULL::integer AS page_id,
    NULL::integer AS up_order,
    NULL::integer AS down_order,
    NULL::boolean AS is_guarded,
    NULL::integer[] AS branch_ids,
    NULL::character varying[] AS branch_codes,
    NULL::text AS row_text,
    NULL::character varying AS parent_title
   FROM (((person p
     CROSS JOIN asset a)
     LEFT JOIN tree t ON (((t.code)::text = (a.code)::text)))
     CROSS JOIN LATERAL ( SELECT (EXISTS ( SELECT 1
                   FROM reach r
                  WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (a.code)::text)))) AS granted) x)) s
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
    NULL::boolean AS is_public,
    NULL::character varying AS page_url,
    NULL::character varying AS part,
    NULL::integer AS page_id,
    NULL::integer AS up_order,
    NULL::integer AS down_order,
    NULL::boolean AS is_guarded,
    NULL::integer[] AS branch_ids,
    NULL::character varying[] AS branch_codes,
    NULL::text AS row_text,
    NULL::character varying AS parent_title
   FROM (person p
     CROSS JOIN asset a)
  WHERE ((a.type)::text = 'page'::text)
  GROUP BY p.account_id, (split_part((a.url)::text, '/'::text, 1))
UNION ALL
 SELECT 'controller'::character varying,
    p.account_id,
    NULL::character varying, NULL::character varying, NULL::character varying,
    (split_part((a.url)::text, '.'::text, 2))::character varying,
    NULL::character varying, NULL::character varying, NULL::character varying, NULL::character varying, NULL::integer, NULL::character varying, NULL::boolean, NULL::character varying, NULL::integer,
    (EXISTS ( SELECT 1
           FROM reach r
          WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (a.code)::text)))),
    false, false,
    NULL::integer, NULL::boolean, NULL::boolean, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::boolean,
    NULL::character varying, NULL::character varying, NULL::integer, NULL::integer, NULL::integer, NULL::boolean, NULL::integer[], NULL::character varying[], NULL::text, NULL::character varying
   FROM (person p
     CROSS JOIN asset a)
  WHERE (((a.type)::text = 'component'::text) AND (split_part((a.url)::text, '.'::text, 2) ~ '^[A-Z]'::text))
UNION ALL
 SELECT 'home'::character varying,
    p.account_id,
    'page'::character varying, (h.code)::character varying, (h.title)::character varying, (h.url)::character varying,
    (split_part((h.url)::text, '/'::text, 1))::character varying,
    (NULLIF(split_part((h.url)::text, '/'::text, 2), ''::text))::character varying,
    NULL::character varying, NULL::character varying, NULL::integer, NULL::character varying, NULL::boolean, NULL::character varying, NULL::integer,
    true, false, false,
    NULL::integer, NULL::boolean, NULL::boolean, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::boolean,
    NULL::character varying, NULL::character varying, NULL::integer, NULL::integer, NULL::integer, NULL::boolean, NULL::integer[], NULL::character varying[], NULL::text, NULL::character varying
   FROM (person p
     CROSS JOIN LATERAL ( SELECT b.code, b.title, b.url
           FROM (asset b
             JOIN tree tb ON (((tb.code)::text = (b.code)::text)))
          WHERE (((b.type)::text = 'page'::text) AND (EXISTS ( SELECT 1
                   FROM reach r
                  WHERE ((r.account_id = p.account_id) AND ((r.code)::text = (b.code)::text)))))
          ORDER BY tb.path, b.code
         LIMIT 1) h)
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
    a.id AS asset_id,
    a.is_active,
    t.is_shown,
    t.depth,
    (CASE WHEN ((a.type)::text = ANY (ARRAY['module'::text, 'group'::text])) THEN ( SELECT (count(*))::integer
           FROM pages d
          WHERE (d.path[1:cardinality(t.path)] = t.path)) END) AS page_count,
    (CASE WHEN ((a.type)::text = 'page'::text) THEN COALESCE(n.total, 0) END) AS part_count,
    t.folder_total,
    t.page_total,
    t.place,
    t.place_total,
    a.is_public,
    (CASE WHEN ((a.type)::text = 'component'::text) THEN split_part((a.url)::text, '.'::text, 1) END)::character varying AS page_url,
    (CASE WHEN ((a.type)::text = 'component'::text) THEN split_part((a.url)::text, '.'::text, 2) END)::character varying AS part,
    a.page_id,
    t.up_order,
    t.down_order,
    (CASE WHEN ((a.type)::text <> 'component'::text) THEN (EXISTS ( SELECT 1
           FROM guard g
          WHERE (g.id = a.id))) END) AS is_guarded,
    (CASE WHEN ((a.type)::text <> 'component'::text) THEN ARRAY( SELECT b.id
           FROM branch b
          WHERE (b.root_id = a.id)
          ORDER BY b.hop, b.id) END) AS branch_ids,
    (CASE WHEN ((a.type)::text <> 'component'::text) THEN ARRAY( SELECT (b.code)::character varying AS code
           FROM branch b
          WHERE ((b.root_id = a.id) AND (b.code IS NOT NULL))
          ORDER BY b.hop, b.id) END) AS branch_codes,
    (CASE WHEN ((a.type)::text <> 'component'::text) THEN ( SELECT to_jsonb(o) FROM asset_registry.asset_registry o WHERE (o.id = a.id)) END)::text AS row_text,
    ( SELECT u.title FROM cat u WHERE (u.code = a.parent_code) LIMIT 1)::character varying AS parent_title
   FROM ((listed t
     JOIN entry a ON (((a.id = t.id) AND (a.page_id IS NOT DISTINCT FROM t.page_id))))
     LEFT JOIN parts n ON ((n.page_id = a.id)))
UNION ALL
 SELECT 'holder'::character varying,
    NULL::integer,
    'role'::character varying, (r.role_no)::character varying, (r.role_name)::character varying, NULL::character varying,
    NULL::character varying, NULL::character varying, NULL::character varying, NULL::character varying, NULL::integer, NULL::character varying, NULL::boolean, NULL::character varying,
    (r.seat)::integer,
    (h.role_no IS NOT NULL), COALESCE(h.given, false), false,
    c.id, NULL::boolean, NULL::boolean, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::integer, NULL::boolean,
    NULL::character varying, NULL::character varying, NULL::integer, NULL::integer, NULL::integer, NULL::boolean, NULL::integer[], NULL::character varying[], NULL::text,
    (h.source)::character varying
   FROM ((cat c
     CROSS JOIN ( SELECT d.role_no, d.role_name, row_number() OVER (ORDER BY d.role_no) AS seat FROM held d GROUP BY d.role_no, d.role_name) r)
     LEFT JOIN holder h ON (((h.role_no = r.role_no) AND (h.code = c.code))))
  WHERE ((c.type)::text = 'page'::text)
  ORDER BY 2, 1, 15, 6;

COMMENT ON VIEW asset_registry.vw_asset_registry IS '授權：asset 是每一個人對目錄裡每一項啟用中資產有沒有授權，連同那一項在側欄怎麼畫；controller 是每一個人對每一支控制器有沒有任何一頁看得到；home 是每一個人的首頁。授權取自 principal.asset_codes：給他自己、他的角色、角色所屬的組織與往上每一層的都算，給一項就是給它和它底下的全部，它往上的每一層也看得到。公開資產（is_public）每一個人都有；未登入的人以帳號編號 0 列出，只有公開資產。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.type IS 'asset＝目錄裡的一項；controller＝一支控制器（給沒登記在目錄的網址比對）；home＝他的首頁：照目錄順序他看得到的第一頁，一頁都沒有就沒有這一列，首頁網址轉到這一頁（沒有時登入了轉到只有外框的首頁，沒登入轉登入頁）；holder＝目錄管理「授權角色」的一列：一個畫面配一個啟用中的角色；catalog＝目錄管理的一列：每一個模組、群組、頁、按鈕，含停用的，跟人無關。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.account_id IS '登入的那一位的識別碼（連線設定 app.account_id）；未登入是 0；[catalog] 是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.asset_type IS '[asset] 資產的種類：module、group、page、component、endpoint、tool。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.code IS '[holder] 角色的 AD；[asset][catalog] 資產代碼；[component] 是畫面的代碼加「.」加按鈕的代號；畫面上標 data-asset 的元素照它比對。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.title IS '[holder] 角色的名稱；[asset] 名稱：側欄、指令面板、分頁上寫的字。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.url IS '[asset] 頁的「控制器/動作」、按鈕的「控制器/動作.代號」、工具的名稱；[controller] 控制器的名稱。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.controller IS '[asset] url 的控制器那一段；沒有網址的是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.action IS '[asset] url 的動作那一段。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.parent_code IS '[asset] 上一層的代碼；模組是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.module_code IS '[asset] 這一項屬於哪個模組；模組是自己；上一層停用的（例如停用的頁底下的元件）是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.seat IS '[holder] 角色排第幾個，照 AD；[asset][catalog] 整份目錄的順序：先照模組，再照群組、頁的 sort_order；首頁轉到他看得到的第一頁照它。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.granted IS '[holder] 這個角色能不能用這個畫面；[asset] 他看不看得到這一項：授權蓋得到，或是蓋得到的那一項往上的一層；[component] 是他按不按得到；[controller] 這支控制器底下有沒有任何一頁他看得到。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.in_menu IS '[asset] 列在功能選單、快速搜尋：他看得到，而且不是端點（登入頁這類）、按鈕；照 seat 的順序。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.given IS '[holder] 能用是因為直接給了這個角色，在「授權角色」拿得掉；[asset] 這一項是不是直接給到他、他的角色、角色所屬組織或往上某一層（角色面板列出的授權）。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.asset_id IS '[holder] 是哪一個畫面；[catalog] 資產的編號（asset_registry 的 id）；還沒填權限 ID 的畫面靠它認。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.is_active IS '[catalog] 這一項自己開著「顯示」。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.is_shown IS '[catalog] 這一項和往上每一層都開著「顯示」，功能選單上才看得到。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.depth IS '[asset] 在功能選單的第幾層：模組是 0，直接在模組底下是 1，其他是 2；[catalog] 第幾層：模組是 0，往下一層加 1。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.page_count IS '[catalog] 模組、群組底下每一層加起來有幾頁；其他種類是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.part_count IS '[catalog] 頁上有幾顆按鈕；其他種類是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.folder_total IS '[catalog] 整份目錄有幾個模組和群組。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.page_total IS '[catalog] 整份目錄有幾頁。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.place IS '[catalog] 在同一層（同一個上一層底下）排第幾個，從 1 開始；模組在模組之間排。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.place_total IS '[catalog] 同一層有幾個。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.is_public IS '[catalog] 不用登入也進得去。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.page_url IS '[asset][catalog] 按鈕所在畫面的網址（「控制器/動作」）；不是按鈕的是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.part IS '[asset][catalog] 按鈕的代號（網址「.」後面那一段）；不是按鈕的是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.page_id IS '[catalog] 按鈕所在畫面的編號（asset_id）；不是按鈕的是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.up_order IS '[catalog] 上移一個要寫的 sort_order；已經是第一個就是自己的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.down_order IS '[catalog] 下移一個要寫的 sort_order；已經是最後一個就是自己的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.is_guarded IS '[catalog] 是目錄管理、角色這兩頁，或它們往上的一層：不能隱藏、移除、搬到別的目錄；按鈕是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.branch_ids IS '[catalog] 它和它底下每一層的目錄、畫面的編號（移除時一起移除）；按鈕是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.branch_codes IS '[catalog] 它和它底下每一層的目錄、畫面的代碼（移除時從授權拿掉）；按鈕是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.row_text IS '[catalog] asset_registry 表上的那一列（JSON），改一項時從它整列帶過來；按鈕是空的。';

COMMENT ON COLUMN asset_registry.vw_asset_registry.parent_title IS '[holder] 從上一層的目錄、部門拿到的，寫從哪裡來；直接給的、不能用的是空的；[catalog] 上一層目錄的名稱；模組是空的。';

GRANT SELECT ON asset_registry.vw_asset_registry TO kunigo;

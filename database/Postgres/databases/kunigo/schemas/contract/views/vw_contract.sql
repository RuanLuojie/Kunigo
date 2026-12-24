-- 合約讀的資料：讓合約範本那一頁、開報價單、下載合約拿到範本、它的檔、可用欄位、一張訂單的合約
CREATE VIEW contract.vw_contract WITH (security_invoker = true) AS
-- 最後修改人員和時間放在最外面：查清單時只替要顯示的那幾筆算
SELECT u.*,
       ((SELECT jsonb_object_agg(p.employee_no, p.name) FROM principal.vw_principal AS p WHERE (p.type)::text = 'user') ->> CASE WHEN u.type = 'template' THEN event_log.changed_no('contract', (u.id)::text) END)::character varying(100) AS changed_by,
       (CASE WHEN u.type = 'template' THEN event_log.changed_text('contract', (u.id)::text) END)::character varying(16) AS changed_text
  FROM (
 SELECT (CASE WHEN rm.id IS NULL THEN 'template' ELSE 'removed' END)::character varying(20) AS type,
        (t.id)::bigint AS id,
        (t.name)::character varying(255) AS name,
        (f.id)::bigint AS file_id,
        (f.name)::character varying(255) AS file_name,
        (NULL)::bytea AS content,
        (a.asks_text)::text AS asks_text,
        (ARRAY(SELECT jsonb_array_elements_text(a.asks)))::text[] AS asks,
        (a.whole_text)::text AS whole_text,
        (a.each_text)::text AS each_text,
        (a.wrong)::text AS wrong,
        (NULL)::text AS filled,
        (NULL)::character varying(10) AS kind,
        (NULL)::integer AS case_id,
        (NULL)::character varying(30) AS order_no,
        (rm.id)::bigint AS removed_id,
        (public.can_undo(rm.created_at))::boolean AS undo,
        (to_char(t.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS created_text,
        (to_jsonb(t) - 'content')::text AS row_text,
        (-t.id)::bigint AS "position",
        (t.created_at)::timestamp with time zone AS created_at
   FROM contract.contract t
   LEFT JOIN LATERAL (SELECT x.id, x.created_at FROM contract.contract x WHERE x.type = 'remove' AND x.parent_id = t.id ORDER BY x.id DESC LIMIT 1) rm ON true
   LEFT JOIN LATERAL (SELECT x.id, x.name, x.fields, x.created_at FROM contract.contract x WHERE x.type = 'file' AND x.parent_id = t.id ORDER BY x.id DESC LIMIT 1) f ON true
   CROSS JOIN LATERAL contract.sort_fields(f.fields) a
  WHERE t.type = 'template'
UNION ALL
 SELECT ('file')::character varying(20) AS type,
        (f.id)::bigint AS id,
        (t.name)::character varying(255) AS name,
        (f.id)::bigint AS file_id,
        (f.name)::character varying(255) AS file_name,
        (f.content)::bytea AS content,
        (NULL)::text AS asks_text,
        (ARRAY(SELECT jsonb_array_elements_text(s.asks) FROM contract.sort_fields(f.fields) s))::text[] AS asks,
        (NULL)::text AS whole_text,
        (NULL)::text AS each_text,
        (NULL)::text AS wrong,
        (NULL)::text AS filled,
        (NULL)::character varying(10) AS kind,
        (NULL)::integer AS case_id,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(16) AS created_text,
        (NULL)::text AS row_text,
        (-f.id)::bigint AS "position",
        (f.created_at)::timestamp with time zone AS created_at
   FROM contract.contract f
   JOIN contract.contract t ON t.id = f.parent_id
  WHERE f.type = 'file'
UNION ALL
 SELECT ('contract')::character varying(20) AS type,
        (c.id)::bigint AS id,
        ('合約_' || o.request_no || '.docx')::character varying(255) AS name,
        (f.id)::bigint AS file_id,
        (f.name)::character varying(255) AS file_name,
        (f.content)::bytea AS content,
        (NULL)::text AS asks_text,
        (NULL)::text[] AS asks,
        (NULL)::text AS whole_text,
        (NULL)::text AS each_text,
        (NULL)::text AS wrong,
        (c.filled)::text AS filled,
        (NULL)::character varying(10) AS kind,
        (o.parent_id)::integer AS case_id,
        (o.request_no)::character varying(30) AS order_no,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (to_char(c.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS created_text,
        (NULL)::text AS row_text,
        (-c.id)::bigint AS "position",
        (c.created_at)::timestamp with time zone AS created_at
   FROM contract.contract c
   JOIN contract.contract f ON f.id = c.parent_id
   JOIN request.vw_request o ON o.id = c.request_id AND o.type = 'O'
  WHERE c.type = 'contract'
UNION ALL
 SELECT ('field')::character varying(20) AS type,
        (k.id)::bigint AS id,
        (k.name)::character varying(255) AS name,
        (NULL)::bigint AS file_id,
        (NULL)::character varying(255) AS file_name,
        (NULL)::bytea AS content,
        (NULL)::text AS asks_text,
        (NULL)::text[] AS asks,
        (NULL)::text AS whole_text,
        (NULL)::text AS each_text,
        (NULL)::text AS wrong,
        (NULL)::text AS filled,
        (k.kind)::character varying(10) AS kind,
        (NULL)::integer AS case_id,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(16) AS created_text,
        (NULL)::text AS row_text,
        (k."position")::bigint AS "position",
        (NULL)::timestamp with time zone AS created_at
   FROM contract.known_fields() k
  ) AS u;

COMMENT ON VIEW contract.vw_contract IS '合約範本那一頁、開報價單、下載合約讀的資料，一樣一列，以 type 區分：template＝一份範本（現在用的檔、檔裡的欄位）；removed＝刪掉的範本；file＝範本的一個檔（含內容）；contract＝一張訂單的合約（範本的檔和要換上去的內容）；field＝範本能用的一個欄位。';

COMMENT ON COLUMN contract.vw_contract.file_id IS '[template][removed][file][contract] 用的是哪一個檔；template 是最新放的那一個。';

COMMENT ON COLUMN contract.vw_contract.name IS '[template][removed][file] 範本的名稱；[contract] 下載時的檔名；[field] 欄位名稱。';

COMMENT ON COLUMN contract.vw_contract.asks_text IS '[template][removed] 客戶填寫欄位每一格，用頓號隔開；沒有是「沒有」。';

COMMENT ON COLUMN contract.vw_contract.asks IS '[template][removed][file] 客戶填寫欄位每一格的名稱，照檔裡出現的順序；沒有是空陣列。';

COMMENT ON COLUMN contract.vw_contract.whole_text IS '[template][removed] 檔裡用到的系統帶的欄位，用頓號隔開。';

COMMENT ON COLUMN contract.vw_contract.each_text IS '[template][removed] 檔裡用到的每一項的欄位，用頓號隔開。';

COMMENT ON COLUMN contract.vw_contract.wrong IS '[template][removed] 檔不能放上去的原因；可以放的是空字串。';

COMMENT ON COLUMN contract.vw_contract.filled IS '[contract] 要換上去的內容，同 contract.filled。';

COMMENT ON COLUMN contract.vw_contract.kind IS '[field] whole＝整份合約一個值；each＝報價單每一項一個值。';

COMMENT ON COLUMN contract.vw_contract.case_id IS '[contract] 哪一個案件：request 的 T 那一列。';

COMMENT ON COLUMN contract.vw_contract.removed_id IS '[removed] 刪除的那一列，復原時刪掉它。';

COMMENT ON COLUMN contract.vw_contract.undo IS '[removed] 還能不能復原。';

COMMENT ON COLUMN contract.vw_contract.row_text IS '[template][removed] 那一列原本的樣子，修改時整列帶過來。';

COMMENT ON COLUMN contract.vw_contract."position" IS '排的順序，小的在上面。';

COMMENT ON COLUMN contract.vw_contract.changed_by IS '最後修改人員：最新的那一筆紀錄是誰做的；沒有紀錄是空的。';
COMMENT ON COLUMN contract.vw_contract.changed_text IS '最後修改時間：最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式。';

GRANT SELECT ON contract.vw_contract TO kunigo;

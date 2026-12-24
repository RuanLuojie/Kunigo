-- 報價讀的資料：讓案件面板、客戶的那一頁拿到一個案件的每一張報價單，算出金額、現在怎樣
CREATE VIEW quotation.vw_quotation WITH (security_invoker = true) AS
 SELECT ('sheet')::character varying(20) AS type,
        (s.id)::bigint AS id,
        (s.request_id)::integer AS case_id,
        (s.quote_no)::character varying(30) AS quote_no,
        (s.template_id)::bigint AS template_id,
        (g.file_id)::bigint AS file_id,
        (s.valid_until)::date AS valid_until,
        (to_char(s.valid_until, 'YYYY-MM-DD'))::character varying(10) AS valid_text,
        (m.items)::text AS items,
        (to_char(m.total, 'FM999,999,999,999,999,990'))::character varying(30) AS total_text,
        (g.times > 0)::boolean AS given,
        (NOT EXISTS (SELECT 1 FROM quotation.quotation x WHERE x.type = 'sheet' AND x.request_id = s.request_id AND x.id > s.id))::boolean AS latest,
        (s.valid_until < (now() AT TIME ZONE (SELECT brand.time_zone()))::date)::boolean AS expired,
        (g.last_at)::timestamp with time zone AS given_at,
        (g.actor_no)::character varying(40) AS given_no,
        (to_char(g.last_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS given_text,
        (to_char(g.last_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD'))::character varying(10) AS given_date,
        (to_char(s.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS created_text,
        (a.created_at)::timestamp with time zone AS applied_at,
        (to_char(a.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS applied_text,
        ((SELECT jsonb_agg(jsonb_build_object('name', e.name, 'value', a.answers ->> e.name) ORDER BY e.n) FROM contract.vw_contract f CROSS JOIN LATERAL unnest(f.asks) WITH ORDINALITY AS e(name, n) WHERE a.id IS NOT NULL AND f.type = 'file' AND f.id = g.file_id))::text AS answers,
        (to_jsonb(s) - 'items' - 'answers')::text AS row_text,
        (-s.id)::bigint AS "position",
        (s.created_at)::timestamp with time zone AS created_at
   FROM quotation.quotation s
   CROSS JOIN LATERAL (SELECT count(*) AS times, max(x.created_at) AS last_at, (array_agg(x.file_id ORDER BY x.id))[1] AS file_id, (array_agg(x.actor_no ORDER BY x.id DESC))[1] AS actor_no FROM quotation.quotation x WHERE x.type = 'give' AND x.parent_id = s.id) g
   LEFT JOIN quotation.quotation a ON a.type = 'apply' AND a.parent_id = s.id
   CROSS JOIN LATERAL (
        SELECT jsonb_agg(e.item || jsonb_build_object(
                   'quantity_text', to_char((e.item ->> 'quantity')::bigint, 'FM9,999,990'),
                   'price_text', to_char((e.item ->> 'price')::bigint, 'FM9,999,999,990'),
                   'amount_text', to_char((e.item ->> 'quantity')::numeric * (e.item ->> 'price')::numeric, 'FM999,999,999,999,999,990')) ORDER BY e.n) AS items,
               sum((e.item ->> 'quantity')::numeric * (e.item ->> 'price')::numeric) AS total
          FROM jsonb_array_elements(s.items) WITH ORDINALITY AS e(item, n)
       ) m
  WHERE s.type = 'sheet';

COMMENT ON VIEW quotation.vw_quotation IS '一張報價單一列（type 是 sheet）：編號、每一項、合計、有效期限、給了客戶沒、客戶申請了沒。';

COMMENT ON COLUMN quotation.vw_quotation.case_id IS '哪一個案件：request 的 T 那一列。';

COMMENT ON COLUMN quotation.vw_quotation.file_id IS '第一次給客戶時範本用的檔；還沒給是空的。';

COMMENT ON COLUMN quotation.vw_quotation.items IS '每一項，JSON 陣列：代號（id）、名稱、數量、單價，和寫成字的數量（quantity_text）、單價（price_text）、小計（amount_text）。';

COMMENT ON COLUMN quotation.vw_quotation.total_text IS '合計，新台幣整數元，三位一個逗號。';

COMMENT ON COLUMN quotation.vw_quotation.given IS '給過客戶沒有；給過就不能改、不能刪。';

COMMENT ON COLUMN quotation.vw_quotation.latest IS '是不是這個案件最新的那一張；不是最新的，客戶看不到、不能申請。';

COMMENT ON COLUMN quotation.vw_quotation.expired IS '過了有效期限沒有。';

COMMENT ON COLUMN quotation.vw_quotation.given_at IS '最近一次給客戶的時刻；還沒給是空的。';

COMMENT ON COLUMN quotation.vw_quotation.given_no IS '最近一次給客戶的是誰：人員的 AD。';

COMMENT ON COLUMN quotation.vw_quotation.given_text IS '最近一次給客戶的時間，照公司設定的時區；還沒給是空的。';

COMMENT ON COLUMN quotation.vw_quotation.given_date IS '報價日期：最近一次給客戶的那一天，照公司設定的時區；還沒給是空的。';

COMMENT ON COLUMN quotation.vw_quotation.applied_at IS '客戶送出申請的時刻。';

COMMENT ON COLUMN quotation.vw_quotation.applied_text IS '客戶送出申請的時間，照公司設定的時區。';

COMMENT ON COLUMN quotation.vw_quotation.answers IS '客戶在申請表單填的內容，照表單的順序，JSON 陣列：名稱（name）、填的字（value）；還沒申請、沒有要填的是空的。';

COMMENT ON COLUMN quotation.vw_quotation.row_text IS '那一列原本的樣子，修改時整列帶過來；不含每一項和申請的內容。';

COMMENT ON COLUMN quotation.vw_quotation."position" IS '排的順序，新的在上面。';

GRANT SELECT ON quotation.vw_quotation TO kunigo;

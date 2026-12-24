-- 客戶清單：讓別的主題讀得到客戶和聯絡人
CREATE VIEW customer.vw_customer WITH (security_invoker = true) AS
 SELECT t.id,
        t.type,
        t.parent_id,
        t.customer_no,
        t.name,
        t.tax_no,
        t.owner_no,
        t.title,
        t.email,
        t.phone,
        t.is_primary,
        t.note,
        t.is_active,
        t.source,
        t.want,
        t.budget,
        t.platform_no,
        t.account_id,
        t.created_at,
        t.updated_at
   FROM customer.customer t;

COMMENT ON VIEW customer.vw_customer IS '客戶、聯絡人和客戶來源的每一列，欄位和 customer 一樣；別的主題讀客戶讀這一支。';

COMMENT ON COLUMN customer.vw_customer.id IS '這一列的識別碼。';

COMMENT ON COLUMN customer.vw_customer.type IS 'company＝客戶（SaaS 的租戶、顧問案的業主；只知道名字的個人也是一家），person＝客戶底下的聯絡人，source＝客戶的一種來源。';

COMMENT ON COLUMN customer.vw_customer.parent_id IS '[person] 屬於哪一家客戶。';

COMMENT ON COLUMN customer.vw_customer.customer_no IS '[company] 客戶編號，例 C-0001；新增時由觸發器接成。';

COMMENT ON COLUMN customer.vw_customer.name IS '客戶名稱、聯絡人的名字、來源的名稱。';

COMMENT ON COLUMN customer.vw_customer.tax_no IS '[company] 統一編號，八碼。同一個統編只能有一家。';

COMMENT ON COLUMN customer.vw_customer.owner_no IS '[company] 負責這家公司的人，存 kunigo_auth 那邊的 AD；跨庫不設外來鍵。';

COMMENT ON COLUMN customer.vw_customer.title IS '[person] 職稱。';

COMMENT ON COLUMN customer.vw_customer.email IS '[person] 收信的位址，通知與單號寄到這裡；存小寫。';

COMMENT ON COLUMN customer.vw_customer.phone IS '[person] 電話。';

COMMENT ON COLUMN customer.vw_customer.is_primary IS '[person] 是不是所屬公司的主要聯絡人。';

COMMENT ON COLUMN customer.vw_customer.note IS '備註。';

COMMENT ON COLUMN customer.vw_customer.is_active IS '[person] 聯絡人還聯不聯絡（例如離職）：假＝不再出現在服務單的聯絡人選單，資料留著。客戶本身不因此從客戶主檔消失。';

COMMENT ON COLUMN customer.vw_customer.source IS '[company] 這家客戶從哪裡來：source 那幾列其中一列的名稱。';

COMMENT ON COLUMN customer.vw_customer.want IS '[company] 想做的項目；開洽詢時是那張單的主旨。';

COMMENT ON COLUMN customer.vw_customer.budget IS '[company] 預算，照客戶講的寫。';

COMMENT ON COLUMN customer.vw_customer.platform_no IS '[company] 從接案平台來的：平台案件編號。';

COMMENT ON COLUMN customer.vw_customer.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

COMMENT ON COLUMN customer.vw_customer.created_at IS '建檔的時刻。新增由欄位預設寫，更新由觸發器帶回原值。';

COMMENT ON COLUMN customer.vw_customer.updated_at IS '最後一次改動的時刻。由 moddatetime 寫。';

GRANT SELECT ON customer.vw_customer TO kunigo;

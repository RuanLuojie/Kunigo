-- 客戶：每一家公司和掛在它底下的聯絡人，讓 PM 知道要跟誰聯絡
CREATE TABLE customer.customer (
    id integer NOT NULL,
    type character varying(10) NOT NULL,
    parent_id integer,
    customer_no character varying(20),
    name character varying(100),
    tax_no character varying(8),
    owner_no character varying(40),
    title character varying(50),
    email character varying(255),
    phone character varying(30),
    is_primary boolean DEFAULT false NOT NULL,
    note text,
    is_active boolean DEFAULT true NOT NULL,
    source character varying(20),
    want character varying(100),
    budget character varying(50),
    platform_no character varying(100),
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT customer_company_check CHECK ((((type)::text <> 'company'::text) OR ((parent_id IS NULL) AND (customer_no IS NOT NULL))))
);

-- 客戶編號的流水號：讓新增的客戶接到下一個編號
CREATE SEQUENCE customer.customer_no_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

COMMENT ON TABLE customer.customer IS '客戶：每一家客戶、底下的聯絡人、客戶的每一種來源同一張表。';

COMMENT ON COLUMN customer.customer.id IS '[每一種] 這一列的識別碼。';

COMMENT ON COLUMN customer.customer.type IS '[每一種] company＝客戶（SaaS 的租戶、顧問案的業主；只知道名字的個人也是一家），person＝客戶底下的聯絡人，source＝客戶的一種來源。';

COMMENT ON COLUMN customer.customer.parent_id IS '[person] 屬於哪一家客戶。';

COMMENT ON COLUMN customer.customer.customer_no IS '[company] 客戶編號，例 C-0001；新增時由觸發器接成。';

COMMENT ON COLUMN customer.customer.name IS '[每一種] 客戶名稱、聯絡人的名字、來源的名稱。';

COMMENT ON COLUMN customer.customer.tax_no IS '[company] 統一編號，八碼。同一個統編只能有一家。';

COMMENT ON COLUMN customer.customer.owner_no IS '[company] 負責這家公司的人，存 kunigo_auth 那邊的 AD；跨庫不設外來鍵。';

COMMENT ON COLUMN customer.customer.title IS '[person] 職稱。';

COMMENT ON COLUMN customer.customer.email IS '[person] 收信的位址，通知與單號寄到這裡；存小寫。';

COMMENT ON COLUMN customer.customer.phone IS '[person] 電話。';

COMMENT ON COLUMN customer.customer.is_primary IS '[person] 是不是所屬公司的主要聯絡人。';

COMMENT ON COLUMN customer.customer.note IS '[每一種] 備註。';

COMMENT ON COLUMN customer.customer.is_active IS '[person] 聯絡人還聯不聯絡（例如離職）：假＝不再出現在服務單的聯絡人選單，資料留著。客戶本身不因此從客戶主檔消失。';

COMMENT ON COLUMN customer.customer.source IS '[company] 這家客戶從哪裡來：source 那幾列其中一列的名稱。';

COMMENT ON COLUMN customer.customer.want IS '[company] 想做的項目；開洽詢時是那張單的主旨。';

COMMENT ON COLUMN customer.customer.budget IS '[company] 預算，照客戶講的寫。';

COMMENT ON COLUMN customer.customer.platform_no IS '[company] 從接案平台來的：平台案件編號。';

COMMENT ON COLUMN customer.customer.created_at IS '[每一種] 建檔的時刻。新增由欄位預設寫，更新由觸發器帶回原值。';

COMMENT ON COLUMN customer.customer.updated_at IS '[每一種] 最後一次改動的時刻。由 moddatetime 寫。';

CREATE SEQUENCE customer.customer_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE customer.customer_id_seq OWNED BY customer.customer.id;

ALTER TABLE ONLY customer.customer ALTER COLUMN id SET DEFAULT nextval('customer.customer_id_seq'::regclass);

ALTER TABLE ONLY customer.customer
    ADD CONSTRAINT customer_customer_no_key UNIQUE (customer_no);

ALTER TABLE ONLY customer.customer
    ADD CONSTRAINT customer_pkey PRIMARY KEY (id);

ALTER TABLE ONLY customer.customer
    ADD CONSTRAINT customer_tax_no_key UNIQUE (tax_no);

CREATE INDEX customer_owner ON customer.customer USING btree (owner_no);

CREATE INDEX customer_parent ON customer.customer USING btree (parent_id);

CREATE UNIQUE INDEX customer_primary ON customer.customer USING btree (parent_id) WHERE is_primary;

CREATE TRIGGER customer_check BEFORE INSERT OR UPDATE ON customer.customer FOR EACH ROW WHEN (NEW.type = 'company') EXECUTE FUNCTION customer.check_customer();

CREATE TRIGGER customer_keep_created_at BEFORE UPDATE ON customer.customer FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER customer_log AFTER INSERT OR UPDATE ON customer.customer FOR EACH ROW WHEN (pg_trigger_depth() = 0 AND NULLIF(current_setting('app.account_id'::text, true), ''::text) IS NOT NULL AND NEW.type IN ('company', 'person')) EXECUTE FUNCTION customer.log_customer();

CREATE TRIGGER customer_moddatetime BEFORE UPDATE ON customer.customer FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

CREATE TRIGGER customer_number BEFORE INSERT ON customer.customer FOR EACH ROW EXECUTE FUNCTION customer.number_customer();

ALTER TABLE ONLY customer.customer
    ADD CONSTRAINT customer_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES customer.customer(id) ON DELETE SET NULL;

COMMENT ON COLUMN customer.customer.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE customer.customer ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON customer.customer USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE ON TABLE customer.customer TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA customer TO kunigo;

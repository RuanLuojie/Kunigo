-- 服務單：PM 開的案件、成立的訂單，一張單一列
CREATE TABLE request.request (
    id integer NOT NULL,
    request_no character varying(30),
    type character varying(10) NOT NULL,
    parent_id integer,
    party_id integer,
    owner_no character varying(40),
    subject text DEFAULT ''::text NOT NULL,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE request.request IS '每一張單，不分種類：T 是 PM 開的案件，O 是成立的訂單。';

COMMENT ON COLUMN request.request.id IS '[每一種] 這一列的識別碼。';

COMMENT ON COLUMN request.request.request_no IS '[每一種] 單號＝種類代碼-年份四碼流水號，例 T-20260001；新增時由觸發器接成，每種單每年從 0001 起算。';

COMMENT ON COLUMN request.request.type IS '[每一種] 單的種類代碼，也是單號字首；種類會增加，選單從既有資料去重。';

COMMENT ON COLUMN request.request.parent_id IS '[O] 從哪一張案件來的：T 那一列。';

COMMENT ON COLUMN request.request.party_id IS '[每一種] 哪一個客戶的單：指 customer 的一列。';

COMMENT ON COLUMN request.request.owner_no IS '[每一種] 負責處理的人，存 AD。';

COMMENT ON COLUMN request.request.subject IS '[每一種] 這張單在清單上的那一行：客戶想做的項目；O 照案件那一張。';

COMMENT ON COLUMN request.request.created_at IS '[每一種] 開單的時刻。';

COMMENT ON COLUMN request.request.updated_at IS '[每一種] 最後一次改動的時刻。';

CREATE SEQUENCE request.request_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE request.request_id_seq OWNED BY request.request.id;

ALTER TABLE ONLY request.request ALTER COLUMN id SET DEFAULT nextval('request.request_id_seq'::regclass);

ALTER TABLE ONLY request.request
    ADD CONSTRAINT request_pkey PRIMARY KEY (id);

ALTER TABLE ONLY request.request
    ADD CONSTRAINT request_request_no_key UNIQUE (request_no);

ALTER TABLE ONLY request.request
    ADD CONSTRAINT request_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES request.request(id);

CREATE UNIQUE INDEX request_order ON request.request USING btree (parent_id) WHERE ((type)::text = 'O'::text);

CREATE INDEX request_party ON request.request USING btree (party_id);

CREATE TRIGGER request_check BEFORE INSERT ON request.request FOR EACH ROW WHEN (NEW.type = 'T') EXECUTE FUNCTION request.check_request();

CREATE TRIGGER request_keep_created_at BEFORE UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER request_log AFTER INSERT ON request.request FOR EACH ROW WHEN (pg_trigger_depth() = 0 AND NULLIF(current_setting('app.account_id'::text, true), ''::text) IS NOT NULL AND NEW.type = 'T') EXECUTE FUNCTION request.log_request();

CREATE TRIGGER request_moddatetime BEFORE UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

CREATE TRIGGER request_number BEFORE INSERT ON request.request FOR EACH ROW EXECUTE FUNCTION request.number_request();

ALTER TABLE ONLY request.request
    ADD CONSTRAINT request_party_id_fkey FOREIGN KEY (party_id) REFERENCES customer.customer(id) ON DELETE SET NULL;

COMMENT ON COLUMN request.request.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE request.request ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON request.request USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE ON TABLE request.request TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA request TO kunigo;

-- 一張單。服務單、之後的請假、IT、RD、PM 單都是這張表的一列，type 是單的種類代碼、也是單號字首；那種單才有的欄位放在 data，往來紀錄放在 messages。
-- 走簽核的單，走哪條流程、停在哪個節點、在等誰、簽核歷程也記在這一列；簽核庫只存流程。
CREATE TABLE request.request (
    id integer NOT NULL,
    request_no character varying(30),
    type character varying(10) NOT NULL,
    status character varying(20) NOT NULL,
    party_id integer,
    applicant_no character varying(40),
    owner_no character varying(40),
    channel character varying(10),
    subject text DEFAULT ''::text NOT NULL,
    data jsonb DEFAULT '{}'::jsonb NOT NULL,
    messages jsonb DEFAULT '[]'::jsonb NOT NULL,
    flow_code character varying(40),
    node_code character varying(40),
    waiting_nos text[],
    waiting_back character varying(40)[] DEFAULT '{}'::character varying[] NOT NULL,
    actions jsonb DEFAULT '[]'::jsonb NOT NULL,
    closed_at timestamp with time zone,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT request_channel_check CHECK (((channel)::text = ANY (ARRAY[('email'::character varying)::text, ('web'::character varying)::text, ('backoffice'::character varying)::text])))
);

COMMENT ON TABLE request.request IS '需求單：每一張單，不分種類。服務單（故障回報、詢問、官網洽詢、業務在後台開的需求）的種類代碼是 T。';

COMMENT ON COLUMN request.request.id IS '這一列的識別碼。';

COMMENT ON COLUMN request.request.request_no IS '單號＝種類代碼-年份四碼流水號，例 T-20260001；新增時由觸發器接成，每種單每年從 0001 起算。';

COMMENT ON COLUMN request.request.type IS '單的種類代碼，也是單號字首；種類會增加，選單從既有資料去重。';

COMMENT ON COLUMN request.request.status IS '處理到哪裡，代碼見 request.fixed_option() 裡屬於這種單的 status；新增沒給就是第一格。';

COMMENT ON COLUMN request.request.party_id IS '外部的人提的單：指 customer 的一個人。';

COMMENT ON COLUMN request.request.applicant_no IS '內部人員提的單：申請人的 AD；客戶提的單是空的。';

COMMENT ON COLUMN request.request.owner_no IS '負責處理的人，存 AD。';

COMMENT ON COLUMN request.request.channel IS '從哪個管道進來：email、web，業務在後台開的是 backoffice；回覆客戶時照原管道回。內部的單是空的。';

COMMENT ON COLUMN request.request.subject IS '這張單在清單上的那一行：服務單是客戶的第一段文字。';

COMMENT ON COLUMN request.request.data IS '這種單才有的欄位，一個欄位一個鍵。[T] severity_code、project_type_code、budget_code（代碼見 request.fixed_option()）、category（分類名稱，選單從既有資料去重）、resolution（怎麼處理的）。';

COMMENT ON COLUMN request.request.messages IS '這張單的往來紀錄，一則一個元素：{"id", "direction": in／out／note, "channel": email／web／backoffice, "message_type"（客戶傳來的是 text／image 等，我們排出的通知是範本代碼）, "body", "file_name", "author_no", "delivered", "detail", "created_at"}。';

COMMENT ON COLUMN request.request.flow_code IS '[F] 走哪一條簽核流程，指 kunigo_flow 裡 flow 列的 code；表單選定申請類別後送出時寫上，沒選就是 Catch_All。';

COMMENT ON COLUMN request.request.node_code IS '[F] 目前停在流程的哪一個節點；還沒送出是空的。';

COMMENT ON COLUMN request.request.waiting_nos IS '[F] 現在在等誰回結果：人員的 AD，或一種節點的代碼（email／check，交給 n8n）；全部人的節點每送出一位就少一位；結束時是空陣列；還沒送出或不走簽核的單是空的（null）。';

COMMENT ON COLUMN request.request.waiting_back IS '加簽出去之前等的是誰；被加簽的人簽完就回到他們，回去之後清空。';

COMMENT ON COLUMN request.request.actions IS '[F] 簽核歷程，一則一個元素，只增不改；寫入端接上這一次的那一則後整份寫回，沒帶 id 的由觸發器補上編號與時刻：{"id", "action": 回的結果（send／return／yes／no／done）, "actor_no": 誰回的（人員的 AD，或功能的代碼）, "remark": 說明, "node_code": 在哪個節點做的, "result": 走了哪一種去向, "next_code": 走到哪個節點, "waiting_nos": 全部人的節點還在等誰, "mail_to", "subject", "body": n8n 寄出的信, "detail": 沒有照做的原因, "created_at"}。';

COMMENT ON COLUMN request.request.closed_at IS '結案的時刻。由觸發器照狀態寫；重新開啟就清空。';

COMMENT ON COLUMN request.request.created_at IS '開單的時刻。';

COMMENT ON COLUMN request.request.updated_at IS '最後一次改動的時刻。';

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

CREATE INDEX request_messages ON request.request USING gin (messages jsonb_path_ops);

CREATE INDEX request_party ON request.request USING btree (party_id);

CREATE INDEX request_type_status ON request.request USING btree (type, status);

-- 待辦照「正在等誰」找。
CREATE INDEX request_waiting ON request.request USING gin (waiting_nos);

CREATE TRIGGER request_keep_created_at BEFORE UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION request.keep_created_at();

CREATE TRIGGER request_mark_closed BEFORE UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION request.mark_request_closed();

CREATE TRIGGER request_moddatetime BEFORE UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION request.moddatetime('updated_at');

CREATE TRIGGER request_notify_queued AFTER UPDATE ON request.request FOR EACH ROW WHEN (((new.flow_code IS NOT NULL) AND (((new.node_code)::text IS DISTINCT FROM (old.node_code)::text) OR (new.waiting_nos IS DISTINCT FROM old.waiting_nos) OR ((new.status)::text IS DISTINCT FROM (old.status)::text)))) EXECUTE FUNCTION request.notify_request_queued();

CREATE TRIGGER request_number BEFORE INSERT ON request.request FOR EACH ROW EXECUTE FUNCTION request.number_request();

CREATE TRIGGER request_number_action BEFORE INSERT OR UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION request.number_request_action();

CREATE TRIGGER request_number_message BEFORE INSERT OR UPDATE ON request.request FOR EACH ROW EXECUTE FUNCTION request.number_request_message();

ALTER TABLE ONLY request.request
    ADD CONSTRAINT request_party_id_fkey FOREIGN KEY (party_id) REFERENCES customer.customer(id) ON DELETE SET NULL;

COMMENT ON COLUMN request.request.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE request.request ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON request.request USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE request.request TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA request TO kunigo;

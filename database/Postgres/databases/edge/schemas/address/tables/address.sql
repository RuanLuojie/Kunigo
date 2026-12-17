CREATE TABLE address.address (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    domain character varying(253) NOT NULL,
    local_part character varying(64),
    forward_to character varying(255),
    enabled boolean,
    note character varying(200),
    status_code integer,
    response jsonb,
    type character varying(20) NOT NULL,
    employee_no character varying(40),
    actor_no character varying(40),
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE address.address IS '用公司的網域註冊的 Mail：轉寄規則（rule）、轉寄目的地（destination）、註冊用信箱（mailbox）、收信程式（script）、公司信箱對到哪個本人信箱（forward），以 type 區分。註冊、改轉寄、停用各寫一筆那一刻的樣子；Kunigo.EdgeJob 把它交給 Cloudflare 後，把 Cloudflare 的回覆寫回同一筆。同一個 Mail 取時間最新的那一筆。';

COMMENT ON COLUMN address.address.id IS '這一筆的識別碼。';

COMMENT ON COLUMN address.address.domain IS '網域，例如 example.com；[rule][forward][forward_delete] 這個 Mail 的網域；[destination][script] 用它找到 Cloudflare 帳號；[mailbox][mailbox_delete] 註冊用信箱的網域，子網域加主網域，例如 rd.example.com。';

COMMENT ON COLUMN address.address.local_part IS '[rule][rule_delete][forward][forward_delete][mailbox][mailbox_delete] @ 前面那一段，例如 contact；和網域合起來就是這個 Mail。';

COMMENT ON COLUMN address.address.forward_to IS '[rule][rule_delete] 收到的信轉給哪個信箱（規則交給收信程式時，是收信程式轉給的那個信箱）；[destination][destination_delete] 本人信箱；[forward][forward_delete] 公司信箱對到的本人信箱。';

COMMENT ON COLUMN address.address.enabled IS '[rule] 收不收信，就是 Cloudflare 轉寄規則上的 enabled。';

COMMENT ON COLUMN address.address.note IS '備註：這個 Mail 給誰用、做什麼；[mailbox] 註冊用信箱的用途；[script] 放上去的收信程式是哪一版。';

COMMENT ON COLUMN address.address.status_code IS 'Cloudflare 回的 HTTP 狀態碼；還沒交給 Cloudflare 的是空的。';

COMMENT ON COLUMN address.address.response IS 'Cloudflare 回的內容原樣記下；還沒交給 Cloudflare 的是空的。';

COMMENT ON COLUMN address.address.type IS 'rule＝公司信箱的轉寄規則（網域層級）；destination＝本人信箱登記為轉寄目的地（Cloudflare 帳號層級；Cloudflare 寄驗證信給本人，本人點了才開始轉寄）；rule_delete＝把公司信箱的轉寄規則從 Cloudflare 刪掉；destination_delete＝把本人信箱從 Cloudflare 的轉寄目的地刪掉；mailbox＝管理員開一個註冊用信箱給一個人（轉寄規則由 vw_address 照它列出來交給 Cloudflare）；mailbox_delete＝刪掉一個註冊用信箱（寫進來 10 秒內刪掉這一列就是復原）；script＝把收信程式（Email Worker kunigo-mail）放上 Cloudflare；forward＝把公司信箱對到哪個本人信箱記到 Workers KV 給收信程式讀；forward_delete＝把那一筆對照從 Workers KV 刪掉。';

COMMENT ON COLUMN address.address.employee_no IS '[mailbox] 使用人：人員的 AD；收到的信轉到他的本人信箱，他被停用、刪除時這個註冊用信箱一起刪掉。';

COMMENT ON COLUMN address.address.actor_no IS '[mailbox][mailbox_delete] 誰寫的這一列、最後改這一列的人：人員的 AD；直接在資料庫寫的是空的。';

COMMENT ON COLUMN address.address.created_at IS '這一筆寫進來的時刻。';

COMMENT ON COLUMN address.address.updated_at IS '最後一次改動的時刻。';

ALTER TABLE ONLY address.address
    ADD CONSTRAINT address_pkey PRIMARY KEY (id);

CREATE INDEX address_mail ON address.address USING btree (domain, local_part, created_at);

CREATE TRIGGER address_keep_created_at BEFORE UPDATE ON address.address FOR EACH ROW EXECUTE FUNCTION address.keep_created_at();

CREATE TRIGGER address_moddatetime BEFORE UPDATE ON address.address FOR EACH ROW EXECUTE FUNCTION address.moddatetime('updated_at');

COMMENT ON COLUMN address.address.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE address.address ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON address.address USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE address.address TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA address TO kunigo;

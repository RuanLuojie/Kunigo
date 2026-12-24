-- 收信位址：註冊用信箱，和每一次交給 Cloudflare 的轉寄、收信設定的開始和結果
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
    action character varying(20),
    code character varying(330),
    attempt integer,
    expires_at timestamp with time zone,
    employee_no character varying(40),
    actor_no character varying(40),
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE address.address IS '用公司的網域註冊的 Mail：註冊用信箱（mailbox、mailbox_delete），和 Kunigo.EdgeJob 每一次交給 Cloudflare 的開始（start）、結果（result），寫了就不改；該交什麼、交好了沒由 vw_address 從這些列算。';

COMMENT ON COLUMN address.address.id IS '[每一種] 這一列的識別碼。';

COMMENT ON COLUMN address.address.domain IS '[每一種] 網域，例如 example.com：[start][result] 用它找到 Cloudflare 的網域和帳號；[mailbox][mailbox_delete] 註冊用信箱的網域，子網域加主網域，例如 rd.example.com。';

COMMENT ON COLUMN address.address.local_part IS '[start][mailbox][mailbox_delete] @ 前面那一段，例如 contact；和網域合起來就是這個 Mail；[start] 的 destination、destination_delete、script 是空的。';

COMMENT ON COLUMN address.address.forward_to IS '[start] 照 action 分：rule、rule_delete 是收到的信轉給哪個信箱（規則交給收信程式時，是收信程式轉給的那個信箱）；destination、destination_delete 是本人信箱；forward、forward_delete 是公司信箱對到的本人信箱。';

COMMENT ON COLUMN address.address.enabled IS '[start] action 是 rule 時收不收信，就是 Cloudflare 轉寄規則上的 enabled。';

COMMENT ON COLUMN address.address.note IS '[start] 這個 Mail 給誰用，action 是 script 時是放上去的收信程式是哪一版；[mailbox][mailbox_delete] 註冊用信箱的用途。';

COMMENT ON COLUMN address.address.status_code IS '[result] Cloudflare 回的 HTTP 狀態碼。';

COMMENT ON COLUMN address.address.response IS '[result] Cloudflare 回的內容原樣記下。';

COMMENT ON COLUMN address.address.type IS '[每一種] start＝開始把一樣東西交給 Cloudflare；result＝Cloudflare 的回覆；mailbox＝管理員開一個註冊用信箱給一個人（轉寄規則由 vw_address 照它列出來交給 Cloudflare）；mailbox_delete＝刪掉一個註冊用信箱（寫進來 10 秒內刪掉這一列就是復原）。';

COMMENT ON COLUMN address.address.action IS '[start] 交的是哪一種：rule＝公司信箱的轉寄規則（網域層級）；rule_delete＝把轉寄規則從 Cloudflare 刪掉；destination＝本人信箱登記為轉寄目的地（Cloudflare 帳號層級；Cloudflare 寄驗證信給本人，本人點了才開始轉寄）；destination_delete＝把本人信箱從轉寄目的地刪掉；script＝把收信程式（Email Worker kunigo-mail）放上 Cloudflare；forward＝把公司信箱對到哪個本人信箱記到 Workers KV 給收信程式讀；forward_delete＝把那一筆對照從 Workers KV 刪掉。';

COMMENT ON COLUMN address.address.code IS '[start][result] Cloudflare 上的哪一樣東西：rule:<Mail>＝這個 Mail 的轉寄規則；destination:<本人信箱>＝這個轉寄目的地；forward:<Mail>＝這個 Mail 的對照；script＝收信程式。建和刪是同一樣東西。';

COMMENT ON COLUMN address.address.attempt IS '[start][result] 這一樣東西第幾次交，從 1 開始；同一樣同一次只能有一列 start、一列 result。';

COMMENT ON COLUMN address.address.expires_at IS '[start] 這一次的時限，比程式等 Cloudflare 的上限長；過了還沒有 result 就是中途停掉了，重做。';

COMMENT ON COLUMN address.address.employee_no IS '[mailbox] 使用人：人員的 AD；收到的信轉到他的本人信箱，他被停用、刪除時這個註冊用信箱一起刪掉。';

COMMENT ON COLUMN address.address.actor_no IS '[mailbox][mailbox_delete] 誰寫的這一列、最後改這一列的人：人員的 AD；直接在資料庫寫的是空的。';

COMMENT ON COLUMN address.address.created_at IS '[每一種] 這一筆寫進來的時刻。';

COMMENT ON COLUMN address.address.updated_at IS '[每一種] 最後一次改動的時刻。';

ALTER TABLE ONLY address.address
    ADD CONSTRAINT address_pkey PRIMARY KEY (id);

CREATE UNIQUE INDEX address_start ON address.address (code, attempt) WHERE type = 'start';

CREATE UNIQUE INDEX address_result ON address.address (code, attempt) WHERE type = 'result';

CREATE INDEX address_mail ON address.address USING btree (domain, local_part, created_at);

CREATE TRIGGER address_check_mailbox BEFORE INSERT OR UPDATE ON address.address FOR EACH ROW WHEN (NEW.type IN ('mailbox', 'mailbox_delete')) EXECUTE FUNCTION address.check_mailbox();

CREATE TRIGGER address_only_undo BEFORE DELETE ON address.address FOR EACH ROW WHEN (OLD.type = 'mailbox_delete') EXECUTE FUNCTION address.only_undo();

CREATE TRIGGER address_keep_created_at BEFORE UPDATE ON address.address FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER address_log AFTER INSERT OR UPDATE ON address.address FOR EACH ROW WHEN (pg_trigger_depth() = 0 AND NULLIF(current_setting('app.account_id'::text, true), ''::text) IS NOT NULL AND (new.type)::text = ANY (ARRAY['mailbox', 'mailbox_delete'])) EXECUTE FUNCTION address.log_mailbox();

CREATE TRIGGER address_log_undone AFTER DELETE ON address.address FOR EACH ROW WHEN (pg_trigger_depth() = 0 AND NULLIF(current_setting('app.account_id'::text, true), ''::text) IS NOT NULL AND (old.type)::text = 'mailbox_delete'::text) EXECUTE FUNCTION address.log_mailbox();

CREATE TRIGGER address_mailbox_queued AFTER INSERT OR UPDATE ON address.address FOR EACH ROW WHEN (NEW.type IN ('mailbox', 'mailbox_delete')) EXECUTE FUNCTION principal.notify_account_queued();

CREATE TRIGGER address_mailbox_undone AFTER DELETE ON address.address FOR EACH ROW WHEN (OLD.type = 'mailbox_delete') EXECUTE FUNCTION principal.notify_account_queued();

CREATE TRIGGER address_moddatetime BEFORE UPDATE ON address.address FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

COMMENT ON COLUMN address.address.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE address.address ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON address.address USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE address.address TO kunigo;

GRANT SELECT, INSERT ON TABLE address.address TO edgejob;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA address TO kunigo, edgejob;

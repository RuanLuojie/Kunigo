-- 主體：組織、角色、人員和他們的辦好、停用、刪除這些事件各一列
CREATE TABLE principal.principal (
    id integer NOT NULL,
    type character varying(50),
    employee_no character varying(40),
    name character varying(100),
    description character varying(500),
    parent_nos text[] DEFAULT '{}'::text[] NOT NULL,
    manager_nos text[] DEFAULT '{}'::text[] NOT NULL,
    email character varying(255),
    password_hash character varying(255),
    asset_codes text[] DEFAULT '{}'::text[] NOT NULL,
    english_name character varying(100),
    forward_to character varying(255),
    mail_id uuid,
    account_id integer,
    code character varying(20),
    rule jsonb,
    seen jsonb,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT application_complete CHECK (((english_name IS NULL) OR ((name IS NOT NULL) AND (forward_to IS NOT NULL)))),
    CONSTRAINT employee_no_digits CHECK (((employee_no)::text ~ '^[0-9]{8,}$'::text)),
    CONSTRAINT english_name_two_parts CHECK (((english_name)::text ~ '^[A-Za-z]+\.[A-Za-z]+$'::text)),
    CONSTRAINT role_belongs_to_organization CHECK ((((type)::text <> 'role'::text) OR (cardinality(parent_nos) >= 1))),
    CONSTRAINT user_has_email CHECK ((((type)::text <> 'user'::text) OR (email IS NOT NULL))),
    CONSTRAINT user_holds_role CHECK ((((type)::text <> 'user'::text) OR (cardinality(parent_nos) >= 1)))
);

COMMENT ON TABLE principal.principal IS '主體：組織（organization）、角色（role）、人員（user）各一列，辦好（ready）、發設定連結（join）、更換密碼（password）、密碼換了（password_changed）、停用（suspend）、刪除（delete）各一列，停用的種類（stop）一種一列，以 type 分辨；彼此的歸屬與管理關係都存對方的 AD，給它的資產存在 asset_codes。';

COMMENT ON COLUMN principal.principal.id IS '[每一種] 唯一識別碼 (Primary Key)';

COMMENT ON COLUMN principal.principal.type IS '[每一種] organization＝組織；role＝角色；user＝人員；password_changed＝一個人員的密碼換了一次：設好、換掉、清掉都算（由觸發器 principal_log_password 寫）；stop＝停用的一種（code 是它的代碼）；suspend＝停用一個人員、角色或組織，delete＝刪除一個人員、角色或組織，每一種停用寫進來的 type 就是 stop 那一列的 code。人員被停用、刪除：他的裝置、登入、權限同時失效；角色、組織被停用、刪除：它給的權限不再算。ready＝辦好一個人員（parent_nos 是他）：資料庫發一條設定連結、排歡迎信；join＝發設定連結：再發一條設定連結、排「新的設定連結」；password＝更換密碼：舊密碼馬上不能用，發一條設定連結、排「登入密碼已換新」；本人用設定連結自己設密碼；建好的人員還沒有 ready 列、也沒有密碼，就是「建立」，還不能登入。';

COMMENT ON COLUMN principal.principal.employee_no IS '[organization][role][user] AD，這一列唯一的識別，別列指向它都存這個值：組織＝99＋兩碼＋0000（例 99180000），角色＝所屬組織去掉最後的 0000＋兩碼＋00（例 99184200），人員＝所持第一個角色去掉最後的 00＋兩碼（例 99184288）；從第 100 個起，組織、角色的兩碼換成 00＋四碼（例 990001000000、991800010000），人員是三碼（例 991842100）。新增時由觸發器 issue_employee_no 接成，不由人填。';

COMMENT ON COLUMN principal.principal.name IS '[organization][role][user][stop][suspend][delete] 名稱：[user] 中文全名；[stop] 這一種停用的名稱，按鈕和狀態都寫它；[organization] 組織名稱；[role] 角色名稱；[suspend][delete] 畫面上打出來確認的那個名稱，直接在資料庫寫的可以不填。';

COMMENT ON COLUMN principal.principal.description IS '[role][organization] 這個角色能做什麼、這個組織做什麼的說明。';

COMMENT ON COLUMN principal.principal.parent_nos IS '[每一種] 這一列屬於誰，存對方的 AD：組織＝上層組織（頂層是空的），角色＝所屬組織，人員＝所持的每一個角色（第一個決定他的 AD 與所屬組織），停用、刪除、密碼更換＝被停用、刪除、換密碼的那一列。';

COMMENT ON COLUMN principal.principal.manager_nos IS '[organization] 這個部門的負責人，存人員的 AD，可以不只一位；職位與人員是空的。職位的管理者＝它所屬部門的負責人；人員的上級＝從他第一個職位的部門往上找，第一個負責人不只他自己的部門的負責人；兩者都由 view 推出，不存。';

COMMENT ON COLUMN principal.principal.email IS '[user] 登入帳號（小寫）。申辦的人員（有英文全名）新增時由觸發器 issue_email 接成公司信箱：英文全名拿掉點、轉小寫＋@＋公司資料的公司網域。';

COMMENT ON COLUMN principal.principal.password_hash IS '[user] 密碼的印鑑樣本：bcrypt（pgcrypto 的 crypt、gen_salt(''bf'')）；密碼不存。本人用設定連結設密碼時由 set_up 寫，更換密碼時由 issue_setup 清空。';


COMMENT ON COLUMN principal.principal.asset_codes IS '[organization][role][user] 給這個主體的每一項資產，存 asset_registry.asset_registry 的 code；[role] 不能按的按鈕另外存一個「-」加按鈕的代碼（例：-work-pm-case.sample）。給一項就是給它和它底下的全部；給組織是給它和它底下每一層的每一個人，給角色是給持有它的每一個人。';

COMMENT ON COLUMN principal.principal.english_name IS '[user] 英文全名，申辦時填：英文字母，用一個點分成兩段（例 Xiaoming.Wang：點前是名、點後是姓）；拿掉點、轉小寫就是公司信箱 @ 前面那一段。';

COMMENT ON COLUMN principal.principal.forward_to IS '[user] 本人信箱，申辦時填：帳號與密碼寄到這裡，公司信箱轉寄到這裡。';

COMMENT ON COLUMN principal.principal.mail_id IS '[ready][join][password] 這次排的信；[suspend][delete] 寄給本人的結束通知；都是 mail.mail 的 id，寫了就不再寄。';

COMMENT ON COLUMN principal.principal.code IS '[stop] 這一種停用的代碼：停用、刪除一個主體的那一列，type 寫它（例 suspend、delete）。';

COMMENT ON COLUMN principal.principal.seen IS '[organization][role][user] 修改時才帶：改的人打開時看到的清單，{"asset_codes": […], "manager_nos": […], "parent_nos": […]}；資料庫照它只動改過的那幾筆（principal.change_lists），存好之後是空的。';

COMMENT ON COLUMN principal.principal.rule IS '[stop] 這一種停用怎麼算：{"state": suspended＝停用、進不來了，deleted＝刪除、清單上也看不到, "mail": 寄給本人的信件範本，沒有就不寄, "icon": 按鈕的圖示, "warn": {人員 user、角色 role、部門 organization 各自按下去之前要看的字；沒寫的不用確認，做完可以復原}}。';

COMMENT ON COLUMN principal.principal.created_at IS '[每一種] 建立時間';

COMMENT ON COLUMN principal.principal.updated_at IS '[每一種] 最後更新時間';

CREATE SEQUENCE principal.principal_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE principal.principal_id_seq OWNED BY principal.principal.id;

ALTER TABLE ONLY principal.principal ALTER COLUMN id SET DEFAULT nextval('principal.principal_id_seq'::regclass);

ALTER TABLE ONLY principal.principal
    ADD CONSTRAINT principal_employee_no_key UNIQUE (employee_no);

ALTER TABLE ONLY principal.principal
    ADD CONSTRAINT principal_pkey PRIMARY KEY (id);

CREATE INDEX principal_email ON principal.principal USING btree (email) WHERE ((type)::text = 'user'::text);

CREATE INDEX principal_asset_codes ON principal.principal USING gin (asset_codes);

CREATE INDEX principal_manager_nos ON principal.principal USING gin (manager_nos);

CREATE INDEX principal_parent_nos ON principal.principal USING gin (parent_nos);

CREATE UNIQUE INDEX principal_stop ON principal.principal USING btree (code) WHERE ((type)::text = 'stop'::text);

CREATE INDEX principal_event ON principal.principal USING btree ((parent_nos[1]), type);

CREATE INDEX principal_type_email ON principal.principal USING btree (type, email) WHERE (((type)::text = 'user'::text) AND (email IS NOT NULL));

CREATE TRIGGER change_lists BEFORE UPDATE ON principal.principal FOR EACH ROW WHEN (new.seen IS NOT NULL) EXECUTE FUNCTION principal.change_lists();

CREATE TRIGGER check_event BEFORE INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['ready', 'join', 'password']) OR principal.is_stop((new.type)::text))) EXECUTE FUNCTION principal.check_event();

CREATE TRIGGER check_principal BEFORE INSERT OR UPDATE OF type, name, english_name, forward_to, description, parent_nos, manager_nos ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'role', 'organization']))) EXECUTE FUNCTION principal.check_principal();

CREATE TRIGGER principal_check_asset_codes BEFORE INSERT OR UPDATE OF asset_codes ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'role', 'organization'])) AND pg_trigger_depth() = 0) EXECUTE FUNCTION principal.check_asset_codes();

CREATE CONSTRAINT TRIGGER principal_keep_admin AFTER INSERT ON principal.principal DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.type)::text = 'password' OR principal.is_stop((new.type)::text))) EXECUTE FUNCTION principal.keep_admin();

CREATE CONSTRAINT TRIGGER principal_keep_admin_changed AFTER UPDATE ON principal.principal DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'role', 'organization'])) AND (new.asset_codes IS DISTINCT FROM old.asset_codes OR new.parent_nos IS DISTINCT FROM old.parent_nos)) EXECUTE FUNCTION principal.keep_admin();

CREATE TRIGGER only_undo BEFORE DELETE ON principal.principal FOR EACH ROW WHEN (principal.is_stop((old.type)::text)) EXECUTE FUNCTION principal.only_undo();

CREATE TRIGGER issue_email BEFORE INSERT ON principal.principal FOR EACH ROW WHEN ((new.english_name IS NOT NULL)) EXECUTE FUNCTION principal.issue_email();

CREATE TRIGGER issue_employee_no BEFORE INSERT ON principal.principal FOR EACH ROW EXECUTE FUNCTION principal.issue_employee_no();

CREATE TRIGGER principal_email_unused BEFORE INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = 'user' AND new.email IS NOT NULL)) EXECUTE FUNCTION principal.check_email_unused();

CREATE TRIGGER principal_account_queued AFTER INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'ready', 'join', 'password']) OR principal.is_stop((new.type)::text))) EXECUTE FUNCTION principal.notify_account_queued();

CREATE TRIGGER principal_welcome_queued AFTER UPDATE OF password_hash ON principal.principal FOR EACH ROW WHEN ((old.password_hash IS NULL AND new.password_hash IS NOT NULL)) EXECUTE FUNCTION principal.notify_account_queued();

CREATE TRIGGER principal_queue_notice AFTER INSERT ON principal.principal FOR EACH ROW WHEN (principal.is_stop((new.type)::text)) EXECUTE FUNCTION principal.queue_notice();

CREATE TRIGGER principal_issue_setup AFTER INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['ready', 'join', 'password']))) EXECUTE FUNCTION principal.issue_setup();

CREATE TRIGGER principal_log_change AFTER INSERT OR UPDATE ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'role', 'organization', 'ready', 'join', 'password']) OR principal.is_stop((new.type)::text))) EXECUTE FUNCTION principal.log_change();

CREATE TRIGGER principal_log_restore AFTER DELETE ON principal.principal FOR EACH ROW WHEN (principal.is_stop((old.type)::text)) EXECUTE FUNCTION principal.log_change();

CREATE TRIGGER principal_mailbox_changed AFTER UPDATE ON principal.principal FOR EACH ROW WHEN (pg_trigger_depth() = 0 AND (new.type)::text = 'user' AND lower(COALESCE(new.forward_to, new.email)) IS DISTINCT FROM lower(COALESCE(old.forward_to, old.email))) EXECUTE FUNCTION principal.mailbox_changed();

CREATE TRIGGER principal_keep_created_at BEFORE UPDATE ON principal.principal FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER principal_moddatetime BEFORE UPDATE ON principal.principal FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

CREATE TRIGGER principal_log_password AFTER UPDATE OF password_hash ON principal.principal FOR EACH ROW WHEN (((new.password_hash)::text IS DISTINCT FROM (old.password_hash)::text)) EXECUTE FUNCTION principal.log_password();

CREATE TRIGGER principal_log_first_password AFTER INSERT ON principal.principal FOR EACH ROW WHEN (new.password_hash IS NOT NULL) EXECUTE FUNCTION principal.log_password();

COMMENT ON COLUMN principal.principal.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE principal.principal ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON principal.principal USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE principal.principal TO kunigo;

GRANT SELECT ON TABLE principal.principal TO mailjob;

GRANT SELECT ON TABLE principal.principal TO edgejob;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA principal TO kunigo;

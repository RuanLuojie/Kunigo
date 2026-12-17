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
    password_changed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    asset_codes text[] DEFAULT '{}'::text[] NOT NULL,
    domain character varying(253),
    english_name character varying(100),
    forward_to character varying(255),
    mail_id uuid,
    actor_no character varying(40),
    detail jsonb,
    account_id integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT application_complete CHECK (((english_name IS NULL) OR ((name IS NOT NULL) AND (forward_to IS NOT NULL)))),
    CONSTRAINT employee_no_eight_digits CHECK (((employee_no)::text ~ '^[0-9]{8}$'::text)),
    CONSTRAINT english_name_two_parts CHECK (((english_name)::text ~ '^[A-Za-z]+\.[A-Za-z]+$'::text)),
    CONSTRAINT role_belongs_to_organization CHECK ((((type)::text <> 'role'::text) OR (cardinality(parent_nos) >= 1))),
    CONSTRAINT user_holds_role CHECK ((((type)::text <> 'user'::text) OR (cardinality(parent_nos) >= 1)))
);

COMMENT ON TABLE principal.principal IS '主體：組織（organization）、角色（role）、人員（user）各一列，停用（suspend）、刪除（delete）各一列，每被新增、修改、辦好、停用、刪除、復原一次另有一列紀錄（change），以 type 分辨；彼此的歸屬與管理關係都存對方的 AD，給它的資產存在 asset_codes。';

COMMENT ON COLUMN principal.principal.id IS '唯一識別碼 (Primary Key)';

COMMENT ON COLUMN principal.principal.type IS 'organization＝組織；role＝角色；user＝人員；change＝紀錄：一個人員、角色或組織被新增、修改、辦好、停用、刪除、復原了一次（由觸發器 principal_log_change 寫）；suspend＝停用一個人員、角色或組織；delete＝刪除一個人員、角色或組織。人員被停用、刪除：他的裝置、登入、權限同時失效；角色、組織被停用、刪除：它給的權限不再算。ready＝辦好一個人員（parent_nos 是他）：資料庫發一條設定連結、排歡迎信；join＝發設定連結：再發一條設定連結、排「新的設定連結」；password＝更換密碼：舊密碼馬上不能用，發一條設定連結、排「登入密碼已換新」；本人用設定連結自己設密碼；建好的人員還沒有 ready 列、也沒有密碼，就是「建立」，還不能登入。';

COMMENT ON COLUMN principal.principal.employee_no IS 'AD，這一列唯一的識別，別列指向它都存這個值：一律八碼：組織＝99＋兩碼＋0000（例 99180000），角色＝所屬組織的前四碼＋兩碼＋00（例 99184200），人員＝所持第一個角色的前六碼＋兩碼（例 99184288）。新增時由觸發器 issue_employee_no 接成，不由人填。';

COMMENT ON COLUMN principal.principal.name IS '名稱：[user] 中文全名；[organization] 組織名稱；[role] 角色名稱。';

COMMENT ON COLUMN principal.principal.description IS '[role] 這個角色能做什麼的說明；[password] 「登入密碼已換新」信裡要多帶的變數（JSON，例：reason、reason_short）。';

COMMENT ON COLUMN principal.principal.parent_nos IS '這一列屬於誰，存對方的 AD：組織＝上層組織（頂層是空的），角色＝所屬組織，人員＝所持的每一個角色（第一個決定他的 AD 與所屬組織），停用與刪除＝被停用、刪除的那一列。';

COMMENT ON COLUMN principal.principal.manager_nos IS '[organization] 這個部門的負責人，存人員的 AD，可以不只一位；職位與人員是空的。職位的管理者＝它所屬部門的負責人；人員的上級＝從他第一個職位的部門往上找，第一個負責人不只他自己的部門的負責人；兩者都由 view 推出，不存。';

COMMENT ON COLUMN principal.principal.email IS '[user] 登入帳號（小寫）。申辦的人員（有英文全名）新增時由觸發器 issue_email 接成公司信箱：英文全名拿掉點、轉小寫＋@＋最上層組織的網域。';

COMMENT ON COLUMN principal.principal.password_hash IS '[user] 密碼的印鑑樣本：bcrypt（pgcrypto 的 crypt、gen_salt(''bf'')）；密碼不存。本人用設定連結設密碼時由 set_password 寫，更換密碼時由 issue_setup 清空。';




COMMENT ON COLUMN principal.principal.password_changed_at IS '[user] 密碼最後更換時刻；由觸發器 principal_password_changed 寫入；登入票簽發早於此時刻即失效。';

COMMENT ON COLUMN principal.principal.asset_codes IS '給這個主體的每一項資產，存 access 庫 asset_registry.asset_registry 的 code；[role] 不能按的按鈕另外存一個「-」加按鈕的代碼（例：-work-pm-case.sample）。給一項就是給它和它底下的全部；給組織是給它和它底下每一層的每一個人，給角色是給持有它的每一個人。';

COMMENT ON COLUMN principal.principal.domain IS '[organization] 公司網域；最上層組織填，底下申辦的人員的公司信箱用它。';

COMMENT ON COLUMN principal.principal.english_name IS '[user] 英文全名，申辦時填：英文字母，用一個點分成兩段（例 Xiaoming.Wang：點前是名、點後是姓）；拿掉點、轉小寫就是公司信箱 @ 前面那一段。';

COMMENT ON COLUMN principal.principal.forward_to IS '[user] 本人信箱，申辦時填：帳號與密碼寄到這裡，公司信箱轉寄到這裡。';

COMMENT ON COLUMN principal.principal.mail_id IS '[ready][join][password] 這次排的信；[suspend][delete] 寄給本人的結束通知；都是 mail 庫 mail.mail 的 id，寫了就不再寄。';

COMMENT ON COLUMN principal.principal.actor_no IS '[change] 做這件事的人的 AD；直接在資料庫寫的是空的。';

COMMENT ON COLUMN principal.principal.detail IS '[change] 做了什麼（JSON）：action 是 create 新增、update 修改、ready 辦好、suspend 停用、delete 刪除、restore 復原；update 多帶 changes，改了的每一個欄位的舊值（from）和新值（to）。';


COMMENT ON COLUMN principal.principal.created_at IS '建立時間';

COMMENT ON COLUMN principal.principal.updated_at IS '最後更新時間';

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


CREATE INDEX principal_type_email ON principal.principal USING btree (type, email) WHERE (((type)::text = 'user'::text) AND (email IS NOT NULL));

CREATE TRIGGER issue_email BEFORE INSERT ON principal.principal FOR EACH ROW WHEN ((new.english_name IS NOT NULL)) EXECUTE FUNCTION principal.issue_email();

CREATE TRIGGER issue_employee_no BEFORE INSERT ON principal.principal FOR EACH ROW EXECUTE FUNCTION principal.issue_employee_no();

CREATE TRIGGER principal_email_unused BEFORE INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = 'user' AND new.email IS NOT NULL)) EXECUTE FUNCTION principal.check_email_unused();

CREATE TRIGGER principal_account_queued AFTER INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY ((ARRAY['user'::character varying, 'suspend'::character varying, 'delete'::character varying, 'ready'::character varying, 'join'::character varying, 'password'::character varying])::text[]))) EXECUTE FUNCTION principal.notify_account_queued();

-- 第一次設密碼（同一筆寫入也排了歡迎信）時也通知
CREATE TRIGGER principal_welcome_queued AFTER UPDATE OF password_hash ON principal.principal FOR EACH ROW WHEN ((old.password_hash IS NULL AND new.password_hash IS NOT NULL)) EXECUTE FUNCTION principal.notify_account_queued();

-- 停用、刪除：排通知信到本人信箱
CREATE TRIGGER principal_queue_notice AFTER INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['suspend', 'delete']))) EXECUTE FUNCTION principal.queue_notice();

-- 辦好、換新密碼：產生密碼、排信
CREATE TRIGGER principal_issue_setup AFTER INSERT ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['ready', 'join', 'password']))) EXECUTE FUNCTION principal.issue_setup();

-- 紀錄：人員、角色、組織被新增、修改；辦好、更換密碼、停用、刪除寫進來；停用、刪除那一列被拿掉（復原）
CREATE TRIGGER principal_log_change AFTER INSERT OR UPDATE ON principal.principal FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['user', 'role', 'organization', 'ready', 'join', 'password', 'suspend', 'delete']))) EXECUTE FUNCTION principal.log_change();

CREATE TRIGGER principal_log_restore AFTER DELETE ON principal.principal FOR EACH ROW WHEN (((old.type)::text = ANY (ARRAY['suspend', 'delete']))) EXECUTE FUNCTION principal.log_change();

CREATE TRIGGER principal_keep_created_at BEFORE UPDATE ON principal.principal FOR EACH ROW EXECUTE FUNCTION principal.keep_created_at();

CREATE TRIGGER principal_moddatetime BEFORE UPDATE ON principal.principal FOR EACH ROW EXECUTE FUNCTION principal.moddatetime('updated_at');

CREATE TRIGGER principal_password_changed BEFORE UPDATE OF password_hash ON principal.principal FOR EACH ROW WHEN (((new.password_hash)::text IS DISTINCT FROM (old.password_hash)::text)) EXECUTE FUNCTION principal.stamp_password_changed();

COMMENT ON COLUMN principal.principal.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE principal.principal ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON principal.principal USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE principal.principal TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA principal TO kunigo;

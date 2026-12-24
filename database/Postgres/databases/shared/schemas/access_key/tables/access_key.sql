-- 登入事件：登入、核准、撤銷、加入碼、設定連結，一事一列，讓 vw_access_key 算出誰能進站
CREATE TABLE access_key.access_key (
    id integer NOT NULL,
    type character varying(20) NOT NULL,
    owner_no character varying(40),
    code character varying(64) DEFAULT replace((gen_random_uuid())::text, '-'::text, ''::text) NOT NULL,
    target_code character varying(64),
    email character varying(255),
    match_number smallint DEFAULT ((floor((random() * (90)::double precision)) + (10)::double precision))::smallint,
    answer_number smallint,
    approved_by character varying(64),
    revoked_by character varying(64),
    revoke_token character varying(64) DEFAULT (replace((gen_random_uuid())::text, '-'::text, ''::text) || replace((gen_random_uuid())::text, '-'::text, ''::text)) NOT NULL,
    secret_hash bytea,
    device_hash bytea,
    expires_at timestamp with time zone,
    used_at timestamp with time zone,
    ip_address inet,
    user_agent character varying(512),
    country character(2),
    ua_brands text,
    ua_full_version text,
    platform text,
    platform_version text,
    mobile text,
    model text,
    arch text,
    bitness text,
    city text,
    region text,
    region_code text,
    postal_code text,
    metro_code text,
    continent text,
    latitude text,
    longitude text,
    timezone text,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE access_key.access_key IS '登入主題發生過的事：登入、核准、撤銷、登出所有裝置、加入碼、設定連結、開始使用的代碼、換了本人信箱、換回本人信箱，一事一列，只有 used_at 會改，以 type 區分。驗密碼、外洩檢查的結果由站台照實寫入，是哪一位人員、擋不擋由觸發器補上，放行與否、有效與否由 vw_access_key 計算。';

COMMENT ON COLUMN access_key.access_key.id IS '[每一種] 編號。';

COMMENT ON COLUMN access_key.access_key.type IS '[每一種] login＝一次登入（票）；approve＝核准一張票；revoke＝撤銷一張票；logout_all＝登出所有裝置；join_code＝加入碼；setup＝設定連結；start＝開始使用的網址上的代碼；mailbox＝本人信箱換了一次；mailbox_back＝按「不是我」換回原本的信箱。';

COMMENT ON COLUMN access_key.access_key.owner_no IS '[每一種] 人員 AD。[login] 信箱對到的人員，由觸發器補上，找不到為空；[approve]、[revoke]、[logout_all]、[join_code]、[setup]、[mailbox]、[mailbox_back] 那一位。';

COMMENT ON COLUMN access_key.access_key.code IS '[每一種] 編號：隨機 32 位十六進位。[join_code] 加入碼（去連字號、大寫）的 SHA-256 十六進位；[setup] 設定連結上的權杖（隨機 32 位十六進位）；[start] 開始使用的網址上的代碼（隨機 32 位十六進位）；[logout_all][mailbox_back] 信上的權杖。';

COMMENT ON COLUMN access_key.access_key.target_code IS '[approve]、[revoke] 是哪一張票（login 的 code）；[mailbox] 換的人拿著的票，不是在畫面上換的是空的；[mailbox_back] 換回到哪一次換之前（mailbox 的 code）。';

COMMENT ON COLUMN access_key.access_key.email IS '[login] 密碼登入輸入的信箱（去頭尾空白、小寫）；[mailbox] 換之前的信箱；[mailbox_back] 換回哪一個。';

COMMENT ON COLUMN access_key.access_key.match_number IS '[login] 核准這張票時要選出的兩位數，新增時隨機產生。';

COMMENT ON COLUMN access_key.access_key.answer_number IS '[approve] 用另一台登入著的裝置核准時選的數字；等不等於那張票的 match_number 由 vw_access_key 判斷。';

COMMENT ON COLUMN access_key.access_key.approved_by IS '[approve] 核准者：核准者那一張票的編號（login 的 code）、加入碼的雜湊（等於 join_code 的 code），或設定連結的權杖（等於 setup 的 code）；加入碼、設定連結用了一次就不能再用。';

COMMENT ON COLUMN access_key.access_key.revoked_by IS '[login] 沒通過的原因：wrong（密碼不對，由站台寫；對不到人員由觸發器寫）、blocked（登入那一刻帳號、信箱或信箱的網域在黑名單上）、locked（黑名單只擋沒登入過的裝置），後兩種由觸發器寫，空為通過；[revoke] 撤銷的原因：logout（登出）、revoke（在我的裝置撤銷）、refuse（拒絕等核准的裝置；站台寫 revoke，那台裝置正在等核准時由觸發器改成 refuse；按「不是我」換回本人信箱時登出的也是 refuse）。';

COMMENT ON COLUMN access_key.access_key.revoke_token IS '[每一種] 安全信「不是我」連結的權杖，新增時隨機產生。';

COMMENT ON COLUMN access_key.access_key.device_hash IS '[login] 那一台瀏覽器的裝置憑證（Cookie kunigo.device）的 SHA-256：同一個值就是同一台裝置，登入幾次都一樣；沒有的是空的，不算加入過。';

COMMENT ON COLUMN access_key.access_key.secret_hash IS '[login] 票根的 SHA-256，每個請求拿票根雜湊加這一次的 IP 對到這一列才算登入。';

COMMENT ON COLUMN access_key.access_key.expires_at IS '[join_code] 加入碼到期時刻，空為不限；[setup] 設定連結到期時刻；重發過的舊連結由 vw_access_key 算成不能用。';

COMMENT ON COLUMN access_key.access_key.used_at IS '[login] 最後一次有人操作的時刻：登入的那一刻，之後這台裝置有人按、打字時由 access_key.keep_alive 換成那一刻。';

COMMENT ON COLUMN access_key.access_key.ip_address IS '[login] 這一次登入的 IP（ip_range.visitor 認出來的）。';

COMMENT ON COLUMN access_key.access_key.user_agent IS '[login] 瀏覽器送來的 User-Agent，算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.country IS '[login] 這一次登入的國家（ISO 兩碼），寫進來時照 IP 查；查不到是空的。';

COMMENT ON COLUMN access_key.access_key.ua_brands IS '[login] 瀏覽器（Sec-CH-UA），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.ua_full_version IS '[login] 瀏覽器完整版本（Sec-CH-UA-Full-Version-List），原樣存。';

COMMENT ON COLUMN access_key.access_key.platform IS '[login] 作業系統（Sec-CH-UA-Platform），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.platform_version IS '[login] 作業系統版本（Sec-CH-UA-Platform-Version），原樣存。';

COMMENT ON COLUMN access_key.access_key.mobile IS '[login] 是不是手機（Sec-CH-UA-Mobile，?1＝是），原樣存。';

COMMENT ON COLUMN access_key.access_key.model IS '[login] 手機型號（Sec-CH-UA-Model），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.arch IS '[login] CPU 架構（Sec-CH-UA-Arch），原樣存。';

COMMENT ON COLUMN access_key.access_key.bitness IS '[login] 32 或 64 位元（Sec-CH-UA-Bitness），原樣存。';

COMMENT ON COLUMN access_key.access_key.city IS '[login] 城市（Cloudflare 規則送的 x-edge-city，ip.src.city）。';

COMMENT ON COLUMN access_key.access_key.region IS '[login] 地區（x-edge-region）。';

COMMENT ON COLUMN access_key.access_key.region_code IS '[login] 地區代碼（x-edge-region-code）。';

COMMENT ON COLUMN access_key.access_key.postal_code IS '[login] 郵遞區號（x-edge-postal-code）。';

COMMENT ON COLUMN access_key.access_key.metro_code IS '[login] 都會區代碼（x-edge-metro-code）。';

COMMENT ON COLUMN access_key.access_key.continent IS '[login] 洲（x-edge-continent）。';

COMMENT ON COLUMN access_key.access_key.latitude IS '[login] 緯度（x-edge-latitude）。';

COMMENT ON COLUMN access_key.access_key.longitude IS '[login] 經度（x-edge-longitude）。';

COMMENT ON COLUMN access_key.access_key.timezone IS '[login] 時區（x-edge-timezone）。';

COMMENT ON COLUMN access_key.access_key.created_at IS '[每一種] 建立時刻；[login] 早於密碼變更即無效。';

COMMENT ON COLUMN access_key.access_key.updated_at IS '[每一種] 最後修改時刻。';

ALTER TABLE access_key.access_key ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME access_key.access_key_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY access_key.access_key
    ADD CONSTRAINT access_key_pkey PRIMARY KEY (id);

ALTER TABLE ONLY access_key.access_key
    ADD CONSTRAINT access_key_code_key UNIQUE (type, code);

CREATE INDEX access_key_target ON access_key.access_key USING btree (target_code, type);

CREATE INDEX access_key_owner ON access_key.access_key USING btree (owner_no, type);

CREATE INDEX access_key_secret ON access_key.access_key USING btree (secret_hash);

CREATE INDEX access_key_login ON access_key.access_key USING btree (COALESCE(owner_no, email), created_at) WHERE ((type)::text = 'login'::text);

CREATE INDEX access_key_used ON access_key.access_key USING btree (owner_no, used_at) WHERE ((type)::text = 'login'::text);

CREATE INDEX access_key_approved ON access_key.access_key USING btree (approved_by) WHERE ((type)::text = 'approve'::text);

CREATE INDEX access_key_token ON access_key.access_key USING btree (revoke_token);

CREATE TRIGGER access_key_country BEFORE INSERT ON access_key.access_key FOR EACH ROW WHEN (new.ip_address IS NOT NULL) EXECUTE FUNCTION ip_range.set_country();

CREATE TRIGGER access_key_check BEFORE INSERT ON access_key.access_key FOR EACH ROW EXECUTE FUNCTION access_key.check_access();

CREATE TRIGGER access_key_account_queued AFTER INSERT ON access_key.access_key FOR EACH ROW WHEN (((new.type)::text = 'login'::text AND new.revoked_by IS NULL)) EXECUTE FUNCTION principal.notify_account_queued();

CREATE TRIGGER access_key_log_event AFTER INSERT ON access_key.access_key FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['login', 'approve', 'logout_all'])) OR ((new.type)::text = 'revoke' AND (new.revoked_by)::text = 'refuse')) EXECUTE FUNCTION access_key.log_event();

CREATE TRIGGER access_key_undo_mailbox AFTER INSERT ON access_key.access_key FOR EACH ROW WHEN ((new.type)::text = 'mailbox_back') EXECUTE FUNCTION access_key.undo_mailbox();

CREATE TRIGGER access_key_keep_created_at BEFORE UPDATE ON access_key.access_key FOR EACH ROW EXECUTE FUNCTION public.keep_created_at();

CREATE TRIGGER access_key_moddatetime BEFORE UPDATE ON access_key.access_key FOR EACH ROW EXECUTE FUNCTION public.moddatetime('updated_at');

COMMENT ON COLUMN access_key.access_key.account_id IS '[每一種] 看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE access_key.access_key ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON access_key.access_key USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE ON TABLE access_key.access_key TO kunigo;

GRANT SELECT ON TABLE access_key.access_key TO mailjob;

GRANT SELECT ON TABLE access_key.access_key TO edgejob;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA access_key TO kunigo;

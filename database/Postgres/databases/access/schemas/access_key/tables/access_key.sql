-- 登入主題發生過的事，只新增不改，一事一列，以 type 區分：
--   device      裝置金鑰：瀏覽器首次登入通過時建立、私鑰不可匯出，只存公鑰；核准後每個請求以它簽名
--   login       一次登入（密碼或通行金鑰），成功失敗皆記錄；通過者即為該裝置的登入，閒置超過 lasts 或登出即結束；
--               站台寫入的登入帶 IP、裝置資訊與票根雜湊，同一個 IP 加同一個裝置名稱核准過才放行，否則待核准
--   approve     核准一台裝置或一筆站台寫入的登入：用已登入的裝置選對數字，或用加入碼
--   revoke      撤銷：登出、裝置、Claude 連線、通行金鑰，或選錯數字、登出所有裝置
--   use         一個簽過名的請求；code 為請求的隨機編號，同一裝置金鑰不可重複（擋重送）
--   logout_all  通知信的「登出所有裝置」
--   join_code   加入碼：第一次使用時供第一台裝置加入；只存雜湊、限用一次
--   setup       設定連結：管理員辦好、發設定連結、更換密碼時發給本人；本人用它設密碼，打開連結的那台裝置同時加入；限用一次、有到期時間
--   connection  Claude 連線（MCP）：只存通行權杖與更新權杖的雜湊
--   renew       Claude 連線換一組權杖
--   passkey     通行金鑰
-- 碰外面的那一步（驗密碼、外洩檢查）由站台做、結果照實寫入；放行、待核准、鎖住、核准對不對、票算不算數由 vw_access 從這些列算。
CREATE TABLE access_key.access_key (
    id integer NOT NULL,
    type character varying(20) NOT NULL,
    owner_no character varying(40),
    code character varying(64) DEFAULT replace((gen_random_uuid())::text, '-'::text, ''::text) NOT NULL,
    device_code character varying(64),
    target_code character varying(64),
    email character varying(255),
    leaked integer,
    public_key bytea,
    credential_id text,
    user_handle bytea,
    sign_count bigint,
    transports text[],
    name character varying(100),
    match_number smallint DEFAULT ((floor((random() * (90)::double precision)) + (10)::double precision))::smallint,
    answer_number smallint,
    approved_by character varying(64),
    revoked_by character varying(64),
    revoke_token character varying(64) DEFAULT (replace((gen_random_uuid())::text, '-'::text, ''::text) || replace((gen_random_uuid())::text, '-'::text, ''::text)) NOT NULL,
    secret_hash bytea,
    refresh_hash bytea,
    lasts interval,
    expires_at timestamp with time zone,
    refresh_expires_at timestamp with time zone,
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

COMMENT ON TABLE access_key.access_key IS '登入主題發生過的事：裝置金鑰、登入、核准、撤銷、簽過名的請求、登出所有裝置、加入碼、設定連結、Claude 連線與換權杖、通行金鑰，只新增不改，一事一列，以 type 區分。驗密碼、外洩檢查的結果由站台照實寫入，放行與否、有效與否由 vw_access 計算。';

COMMENT ON COLUMN access_key.access_key.id IS '編號。';

COMMENT ON COLUMN access_key.access_key.type IS 'device＝裝置金鑰；login＝一次登入；approve＝核准裝置；revoke＝撤銷；use＝簽過名的請求；logout_all＝登出所有裝置；join_code＝加入碼；setup＝設定連結；connection＝Claude 連線；renew＝Claude 連線換權杖；passkey＝通行金鑰。';

COMMENT ON COLUMN access_key.access_key.owner_no IS '人員 AD。[login] 信箱或通行金鑰的主人，找不到為空；[device]、[approve]、[revoke]、[logout_all]、[join_code]、[setup]、[connection]、[renew]、[passkey] 那一位。';

COMMENT ON COLUMN access_key.access_key.code IS '編號：隨機 32 位十六進位。[use] 請求的隨機編號，同一裝置金鑰內唯一；[join_code] 加入碼（去連字號、大寫）的 SHA-256 十六進位；[setup] 設定連結上的權杖（隨機 32 位十六進位）；[logout_all] 信上的權杖。';

COMMENT ON COLUMN access_key.access_key.device_code IS '[login] 登入的裝置金鑰編號（device 的 code）：同一人同一公鑰沿用，沒有就是新的；[use] 簽名的裝置金鑰；[approve] 被核准的裝置金鑰；[revoke] 撤銷時用的裝置金鑰。';

COMMENT ON COLUMN access_key.access_key.target_code IS '[revoke] 撤銷的是哪一列（login、device、connection、passkey 的 code）；[renew] 換權杖的連線（connection 的 code）；[approve] 核准的是哪一筆站台寫入的登入（login 的 code），空為核准裝置金鑰。';

COMMENT ON COLUMN access_key.access_key.email IS '[login] 密碼登入輸入的信箱（去頭尾空白、小寫）。';

COMMENT ON COLUMN access_key.access_key.leaked IS '[login] 密碼在外洩資料中出現的次數（Have I Been Pwned）。';

COMMENT ON COLUMN access_key.access_key.public_key IS '[device] 裝置金鑰公鑰（SPKI，ECDSA P-256），驗證請求簽名用；[login] 登入時簽名的公鑰；[passkey] 通行金鑰公鑰（COSE）。';

COMMENT ON COLUMN access_key.access_key.credential_id IS '[passkey] 金鑰識別碼（Base64）；[login] 通行金鑰登入使用的識別碼。';

COMMENT ON COLUMN access_key.access_key.user_handle IS '[passkey] 使用者代碼：帳號編號的 UTF-8。';

COMMENT ON COLUMN access_key.access_key.sign_count IS '[passkey] 建立時的簽章次數；[login] 通行金鑰驗證通過時的簽章次數（未通過為空）。目前次數取兩者最大值。';

COMMENT ON COLUMN access_key.access_key.transports IS '[passkey] 驗證器傳輸方式（usb、nfc、ble、internal、hybrid）。';

COMMENT ON COLUMN access_key.access_key.name IS '[passkey] 名稱，顯示於我的裝置。';

COMMENT ON COLUMN access_key.access_key.match_number IS '[device] 核准時須選出的兩位數，新增時隨機產生。';

COMMENT ON COLUMN access_key.access_key.answer_number IS '[approve] 用已核准的裝置核准時選的數字：核准裝置金鑰時等於那台的 match_number 才寫 approve、不等寫 revoke mismatch；核准站台寫入的登入時照選的寫入，等不等於那筆登入的 match_number 由 vw_access 判斷。';

COMMENT ON COLUMN access_key.access_key.approved_by IS '[approve] 核准者：已核准的裝置金鑰編號、核准者那一筆登入的編號（login 的 code），加入碼的雜湊（等於 join_code 的 code），或設定連結的權杖（等於 setup 的 code）；加入碼、設定連結即用掉；[connection] 同意授權時的裝置金鑰。';

COMMENT ON COLUMN access_key.access_key.revoked_by IS '[login] 未通過的原因：no_key（未帶裝置金鑰）、locked（未知裝置連續錯誤）、wrong、leaked、passkey、blocked（登入那一刻帳號、信箱或信箱的網域在黑名單上），空為通過；[revoke] 撤銷的原因或撤銷者：logout、mismatch（數字選錯）、logout_all，或撤銷者的裝置金鑰編號。';

COMMENT ON COLUMN access_key.access_key.revoke_token IS '通知信「登出所有裝置」連結的權杖，新增時隨機產生。';

COMMENT ON COLUMN access_key.access_key.secret_hash IS '[connection] 通行權杖的 SHA-256；[login] 站台寫入的登入：票根的 SHA-256，每個請求拿票根雜湊加這一次的 IP 對到這一列才算登入。';

COMMENT ON COLUMN access_key.access_key.refresh_hash IS '[connection] 更新權杖的 SHA-256。';

COMMENT ON COLUMN access_key.access_key.lasts IS '[login] 閒置多久後登入結束（n8n 的 AUTH_IDLE_MINUTES）；[connection] 通行權杖效期長度。';

COMMENT ON COLUMN access_key.access_key.expires_at IS '[connection] 通行權杖到期時刻；[join_code] 加入碼到期時刻，空為不限；[setup] 設定連結到期時刻；重發過的舊連結由 vw_access 算成不能用。';

COMMENT ON COLUMN access_key.access_key.refresh_expires_at IS '[connection] 更新權杖到期時刻。';

COMMENT ON COLUMN access_key.access_key.ip_address IS '[login] 站台寫入的登入：這一次登入的 IP（Cloudflare 的 CF-Connecting-IP）；空為 n8n 寫入的舊登入。';

COMMENT ON COLUMN access_key.access_key.user_agent IS '[login] 站台寫入的登入：瀏覽器送來的 User-Agent，算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.country IS '[login] 站台寫入的登入：這一次登入的國家（ISO 兩碼，Cloudflare 的 CF-IPCountry）；拿不到國家是空的。';

COMMENT ON COLUMN access_key.access_key.ua_brands IS '[login] 站台寫入的登入：瀏覽器（Sec-CH-UA），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.ua_full_version IS '[login] 站台寫入的登入：瀏覽器完整版本（Sec-CH-UA-Full-Version-List），原樣存。';

COMMENT ON COLUMN access_key.access_key.platform IS '[login] 站台寫入的登入：作業系統（Sec-CH-UA-Platform），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.platform_version IS '[login] 站台寫入的登入：作業系統版本（Sec-CH-UA-Platform-Version），原樣存。';

COMMENT ON COLUMN access_key.access_key.mobile IS '[login] 站台寫入的登入：是不是手機（Sec-CH-UA-Mobile，?1＝是），原樣存。';

COMMENT ON COLUMN access_key.access_key.model IS '[login] 站台寫入的登入：手機型號（Sec-CH-UA-Model），原樣存。算裝置名稱用。';

COMMENT ON COLUMN access_key.access_key.arch IS '[login] 站台寫入的登入：CPU 架構（Sec-CH-UA-Arch），原樣存。';

COMMENT ON COLUMN access_key.access_key.bitness IS '[login] 站台寫入的登入：32 或 64 位元（Sec-CH-UA-Bitness），原樣存。';

COMMENT ON COLUMN access_key.access_key.city IS '[login] 站台寫入的登入：城市（Cloudflare 的 cf-ipcity）。';

COMMENT ON COLUMN access_key.access_key.region IS '[login] 站台寫入的登入：地區（cf-region）。';

COMMENT ON COLUMN access_key.access_key.region_code IS '[login] 站台寫入的登入：地區代碼（cf-region-code）。';

COMMENT ON COLUMN access_key.access_key.postal_code IS '[login] 站台寫入的登入：郵遞區號（cf-postal-code）。';

COMMENT ON COLUMN access_key.access_key.metro_code IS '[login] 站台寫入的登入：都會區代碼（cf-metro-code）。';

COMMENT ON COLUMN access_key.access_key.continent IS '[login] 站台寫入的登入：洲（cf-ipcontinent）。';

COMMENT ON COLUMN access_key.access_key.latitude IS '[login] 站台寫入的登入：緯度（cf-iplatitude）。';

COMMENT ON COLUMN access_key.access_key.longitude IS '[login] 站台寫入的登入：經度（cf-iplongitude）。';

COMMENT ON COLUMN access_key.access_key.timezone IS '[login] 站台寫入的登入：時區（cf-timezone）。';

COMMENT ON COLUMN access_key.access_key.created_at IS '建立時刻；[login] 早於密碼變更即無效。';

COMMENT ON COLUMN access_key.access_key.updated_at IS '最後修改時刻。';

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

-- 編號唯一；[use] 同一裝置金鑰的請求編號唯一
ALTER TABLE ONLY access_key.access_key
    ADD CONSTRAINT access_key_code_key UNIQUE NULLS NOT DISTINCT (type, device_code, code);

CREATE INDEX access_key_target ON access_key.access_key USING btree (target_code, type);

CREATE INDEX access_key_device ON access_key.access_key USING btree (device_code, type, created_at);

CREATE INDEX access_key_owner ON access_key.access_key USING btree (owner_no, type);

CREATE INDEX access_key_public_key ON access_key.access_key USING btree (public_key) WHERE ((type)::text = 'device'::text);

CREATE INDEX access_key_refresh ON access_key.access_key USING btree (refresh_hash);

CREATE INDEX access_key_secret ON access_key.access_key USING btree (secret_hash);

CREATE INDEX access_key_ticket ON access_key.access_key USING btree (owner_no, ip_address) WHERE ((type)::text = 'login'::text AND ip_address IS NOT NULL);

CREATE INDEX access_key_token ON access_key.access_key USING btree (revoke_token);

CREATE TRIGGER access_key_account_queued AFTER INSERT ON access_key.access_key FOR EACH ROW WHEN (((new.type)::text = 'login'::text AND new.revoked_by IS NULL)) EXECUTE FUNCTION access_key.notify_account_queued();

CREATE TRIGGER access_key_log_event AFTER INSERT ON access_key.access_key FOR EACH ROW WHEN (((new.type)::text = ANY (ARRAY['login', 'approve', 'logout_all']))) EXECUTE FUNCTION access_key.log_event();

CREATE TRIGGER access_key_keep_created_at BEFORE UPDATE ON access_key.access_key FOR EACH ROW EXECUTE FUNCTION access_key.keep_created_at();

CREATE TRIGGER access_key_moddatetime BEFORE UPDATE ON access_key.access_key FOR EACH ROW EXECUTE FUNCTION access_key.moddatetime('updated_at');

COMMENT ON COLUMN access_key.access_key.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE access_key.access_key ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON access_key.access_key USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE access_key.access_key TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA access_key TO kunigo;

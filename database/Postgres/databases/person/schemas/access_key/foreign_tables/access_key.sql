-- 設定連結：本體在 access 庫的 access_key.access_key；辦好、發設定連結、更換密碼時寫一筆 setup。只掛寫設定連結用得到的欄，其他欄照那一張表的預設值
CREATE FOREIGN TABLE access_key.access_key (
    type character varying(20) NOT NULL,
    owner_no character varying(40),
    code character varying(64) NOT NULL,
    expires_at timestamp with time zone
)
SERVER access
OPTIONS (schema_name 'access_key', table_name 'access_key');

COMMENT ON FOREIGN TABLE access_key.access_key IS '本體在 access 庫的 access_key.access_key；這裡只用來寫設定連結。';

GRANT SELECT, INSERT ON access_key.access_key TO kunigo;

-- 加入碼：本體在 access 庫的 access_key.access_key；辦好時寫一筆 join_code（只存雜湊）。只掛寫加入碼用得到的欄，其他欄照那一張表的預設值
CREATE FOREIGN TABLE access_key.access_key (
    type character varying(20) NOT NULL,
    owner_no character varying(40),
    code character varying(64) NOT NULL
)
SERVER access
OPTIONS (schema_name 'access_key', table_name 'access_key');

COMMENT ON FOREIGN TABLE access_key.access_key IS '本體在 access 庫的 access_key.access_key；這裡只用來寫加入碼。';

GRANT SELECT, INSERT ON access_key.access_key TO kunigo;

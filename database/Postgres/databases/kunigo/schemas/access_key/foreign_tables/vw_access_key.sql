-- 登入外部表：讓樣品確認問 shared 庫某一位人員能不能進案件那一頁
CREATE FOREIGN TABLE access_key.vw_access_key (
    type character varying(20),
    account_id integer,
    code character varying(64),
    active boolean
)
SERVER shared
OPTIONS (schema_name 'access_key', table_name 'vw_access_key');

COMMENT ON FOREIGN TABLE access_key.vw_access_key IS '本體在 shared 庫的 access_key.vw_access_key；這裡只用 entry：一位人員（account_id）能不能進（active）一頁（code）。';

GRANT SELECT ON access_key.vw_access_key TO kunigo;

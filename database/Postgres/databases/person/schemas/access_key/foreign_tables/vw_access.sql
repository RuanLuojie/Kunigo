-- 登入：本體在 access 庫的 access_key.vw_access；這裡只用來數一個人現在登入著幾台裝置，只掛用得到的欄
CREATE FOREIGN TABLE access_key.vw_access (
    type character varying(20),
    employee_no character varying(40),
    active boolean
)
SERVER access
OPTIONS (schema_name 'access_key', table_name 'vw_access');

COMMENT ON FOREIGN TABLE access_key.vw_access IS '本體在 access 庫的 access_key.vw_access；這裡只用來數一個人現在登入著幾台裝置（type 是 ticket、active 是 true 的列）。';

GRANT SELECT ON access_key.vw_access TO kunigo;

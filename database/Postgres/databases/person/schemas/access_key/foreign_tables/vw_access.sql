-- 登入：本體在 access 庫的 access_key.vw_access；這裡用來數一個人現在登入著幾台裝置、找他現在能用的設定連結，只掛用得到的欄
CREATE FOREIGN TABLE access_key.vw_access (
    type character varying(20),
    employee_no character varying(40),
    code character varying(64),
    active boolean,
    expires_at timestamp with time zone
)
SERVER access
OPTIONS (schema_name 'access_key', table_name 'vw_access');

COMMENT ON FOREIGN TABLE access_key.vw_access IS '本體在 access 庫的 access_key.vw_access；這裡用來數一個人現在登入著幾台裝置（type 是 ticket、active 是 true 的列），和找他現在能用的設定連結（type 是 setup、active 是 true 的列）。';

GRANT SELECT ON access_key.vw_access TO kunigo;

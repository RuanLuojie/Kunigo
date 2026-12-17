-- 本體在 access 庫的 access_key.vw_access；這裡只拿每一次登入是誰、過了沒、什麼時候
CREATE FOREIGN TABLE access_key.vw_access (
    type character varying(20),
    employee_no character varying(40),
    step character varying(20),
    first_at timestamp with time zone
)
SERVER access
OPTIONS (schema_name 'access_key', table_name 'vw_access');

COMMENT ON FOREIGN TABLE access_key.vw_access IS '本體在 access 庫的 access_key.vw_access；[login][ticket] 一次登入，step 是 done 的是登入成功。';

GRANT SELECT ON access_key.vw_access TO kunigo;

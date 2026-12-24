-- 密碼更換的紀錄：一個人員的密碼每換一次記一列
CREATE OR REPLACE FUNCTION principal.log_password() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO principal.principal (type, parent_nos) VALUES ('password_changed', ARRAY[(NEW.employee_no)::text]);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.log_password() IS '人員的密碼設好、換掉、清掉時記一列 password_changed；登入早於最後一列的那些裝置都要重新登入（vw_access_key 算）。';

-- 第一次使用：還沒有任何人員時，建最上層組織（帶公司網域）、管理員角色、第一位人員（密碼直接寫成 bcrypt 印鑑樣本，不寄歡迎信），並讓他當組織負責人
-- 同時有兩個人送出時，用 advisory lock 排隊，第二個看到已經有人員就停
CREATE FUNCTION principal.start(company text, company_domain text, user_name text, user_email text, user_password text) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    org text;
    role text;
    person text;
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('principal.start'));
    IF EXISTS (SELECT 1 FROM principal.principal WHERE (type)::text = 'user') THEN
        RAISE EXCEPTION 'already started' USING ERRCODE = 'unique_violation';
    END IF;

    INSERT INTO principal.principal (type, name, domain)
    VALUES ('organization', company, lower(company_domain))
    RETURNING employee_no INTO org;

    INSERT INTO principal.principal (type, name, parent_nos, asset_codes)
    VALUES ('role', '管理員', ARRAY[org], ARRAY['personal', 'manage', 'work'])
    RETURNING employee_no INTO role;

    INSERT INTO principal.principal (type, name, email, parent_nos, password_hash, password_changed_at)
    VALUES ('user', user_name, lower(user_email), ARRAY[role], principal.crypt(user_password, principal.gen_salt('bf', 10)), now())
    RETURNING employee_no INTO person;

    UPDATE principal.principal SET manager_nos = ARRAY[person] WHERE (employee_no)::text = org;

    RETURN person;
END;
$$;

COMMENT ON FUNCTION principal.start(text, text, text, text, text) IS '第一次使用：還沒有任何人員時建最上層組織、管理員角色（personal、manage、work）、第一位人員（帶密碼）並讓他當組織負責人，回傳他的 AD；已經有人員時丟 unique_violation。';

GRANT EXECUTE ON FUNCTION principal.start(text, text, text, text, text) TO kunigo;

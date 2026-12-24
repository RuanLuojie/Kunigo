-- 第一次使用：讓第一位管理員一次建好公司、自己的帳號、公司資料，記下這次登入並核准這台裝置
CREATE OR REPLACE FUNCTION principal.start_up(code text, company text, company_domain text, user_name text, user_email text, user_password text, site text, login jsonb) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    letters text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    org text;
    role text;
    person text;
    joined text;
BEGIN
    company := btrim(company);
    company_domain := btrim(company_domain);
    user_name := btrim(user_name);
    user_email := btrim(user_email);

    PERFORM pg_advisory_xact_lock(hashtext('principal.start_up'));
    PERFORM public.refuse(CASE WHEN principal.is_started() THEN '已經有人員了，請直接登入' END);
    PERFORM public.refuse(CASE WHEN NOT EXISTS (SELECT 1 FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'start' AND (v.code)::text = start_up.code AND v.active) THEN '要用裝 Kunigo 時印出來的網址打開' END);
    PERFORM public.refuse(VARIADIC ARRAY(SELECT f.message FROM principal.start_faults(company, company_domain, user_name, user_email, user_password, user_password, site) AS f));

    INSERT INTO principal.principal (type, name)
    VALUES ('organization', company)
    RETURNING employee_no INTO org;

    INSERT INTO principal.principal (type, name, parent_nos, asset_codes)
    VALUES ('role', '管理員', ARRAY[org], ARRAY['personal', 'manage', 'work'])
    RETURNING employee_no INTO role;

    INSERT INTO principal.principal (type, name, email, parent_nos, password_hash)
    VALUES ('user', user_name, lower(user_email), ARRAY[role], public.crypt(user_password, public.gen_salt('bf', 10)))
    RETURNING employee_no INTO person;

    UPDATE principal.principal SET manager_nos = ARRAY[person] WHERE (employee_no)::text = org;

    PERFORM brand.set_up(company, company_domain, user_email, site);

    SELECT encode(public.digest(string_agg(substr(letters, (get_byte(public.gen_random_bytes(1), 0) % length(letters)) + 1, 1), ''), 'sha256'), 'hex')
      INTO joined
      FROM generate_series(1, 12);

    PERFORM access_key.issue_key('join_code', person, joined, now() + interval '10 minutes');

    PERFORM access_key.join_device(person, lower(user_email), login, joined);
END;
$$;

COMMENT ON FUNCTION principal.start_up(text, text, text, text, text, text, text, jsonb) IS '第一次使用一次做完：code 是開始使用的網址上的代碼；建組織（company）、管理員角色、第一位人員（user_name、user_email、user_password）、公司資料（company、company_domain，site 是站台網址）、加入碼，記下這次登入，沒被擋就用加入碼核准這台裝置（login 同 access_key.join_device）；填的字去掉前後的空白；已經有人員、代碼不對、有一格不合規則時擋下，錯誤訊息是給他看的字。';

GRANT EXECUTE ON FUNCTION principal.start_up(text, text, text, text, text, text, text, jsonb) TO kunigo;

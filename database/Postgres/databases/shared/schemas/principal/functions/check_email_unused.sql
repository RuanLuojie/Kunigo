-- 公司信箱不重複：人員新增時公司信箱已經有沒停用、沒刪除的人在用就擋下
CREATE OR REPLACE FUNCTION principal.check_email_unused() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('principal.email:' || (NEW.email)::text));
    IF EXISTS (SELECT 1 FROM principal.principal AS u
                WHERE (u.type)::text = 'user' AND (u.email)::text = (NEW.email)::text
                  AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS e WHERE e.no = (u.employee_no)::text)) THEN
        RAISE EXCEPTION '這個公司信箱已經有人用了' USING ERRCODE = 'unique_violation', CONSTRAINT = 'principal_email';
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.check_email_unused() IS '人員新增時：公司信箱已經有沒停用、沒刪除的人在用就擋下，回「這個公司信箱已經有人用了」；停用、刪除的人不佔公司信箱。';

-- 人員新增時：公司信箱已經有沒停用、沒刪除的人在用，就擋下（停用、刪除的人不佔公司信箱，同一個人刪掉後可以重新申請拿回原本的信箱）
-- 同一個信箱同時新增兩筆時，用交易鎖排隊，第二筆看得到第一筆
CREATE FUNCTION principal.check_email_unused() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('principal.email:' || (NEW.email)::text));
    IF EXISTS (SELECT 1 FROM principal.principal AS u
                WHERE (u.type)::text = 'user' AND (u.email)::text = (NEW.email)::text
                  AND NOT EXISTS (SELECT 1 FROM principal.principal AS e
                                   WHERE (e.type)::text IN ('suspend', 'delete') AND e.parent_nos @> ARRAY[(u.employee_no)::text])) THEN
        RAISE EXCEPTION '這個公司信箱已經有人用了' USING ERRCODE = 'unique_violation', CONSTRAINT = 'principal_email';
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.check_email_unused() IS '人員新增時：公司信箱已經有沒停用、沒刪除的人在用就擋下，回「這個公司信箱已經有人用了」；停用、刪除的人不佔公司信箱。';

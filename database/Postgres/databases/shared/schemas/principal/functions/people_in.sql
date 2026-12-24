-- 進得來的人員：沒停用、沒刪除的每一位，和他的密碼最近一次換過的時間
CREATE OR REPLACE FUNCTION principal.people_in() RETURNS TABLE(account_id integer, employee_no character varying, email character varying, name character varying, password_changed_at timestamp with time zone)
    LANGUAGE sql STABLE
    AS $$
    SELECT u.id, u.employee_no, u.email, u.name,
           (SELECT max(x.created_at) FROM principal.principal AS x WHERE x.parent_nos[1] = (u.employee_no)::text AND (x.type)::text = 'password_changed')
      FROM principal.principal AS u
     WHERE (u.type)::text = 'user'
       AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS e WHERE e.no = (u.employee_no)::text);
$$;

COMMENT ON FUNCTION principal.people_in() IS '沒停用、沒刪除的每一位人員；password_changed_at 是他的密碼最近一次換過的時間，沒換過是空的，那之前的登入都不算。';

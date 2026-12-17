-- 公司信箱：申辦的人員新增時，照英文全名（拿掉點、轉小寫）與他第一個角色往上到最上層組織的網域接成；和 AD 一樣不由人填。登入時輸入的信箱一律轉小寫比對，所以存小寫。
CREATE FUNCTION principal.issue_email() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    WITH RECURSIVE up AS (
        SELECT o.employee_no, o.parent_nos, o.domain
          FROM principal.principal AS r
          JOIN principal.principal AS o ON o.employee_no = r.parent_nos[1]
         WHERE r.employee_no = NEW.parent_nos[1]
        UNION ALL
        SELECT p.employee_no, p.parent_nos, p.domain
          FROM up
          JOIN principal.principal AS p ON p.employee_no = up.parent_nos[1]
    )
    SELECT lower(replace(NEW.english_name, '.', '')) || '@' || up.domain INTO NEW.email
      FROM up
     WHERE cardinality(up.parent_nos) = 0;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.issue_email() IS '申辦的人員新增時接成公司信箱：英文全名拿掉點、轉小寫＋@＋他第一個角色往上到最上層組織的網域；登入時輸入的信箱一律轉小寫比對，所以存小寫。';

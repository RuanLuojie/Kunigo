CREATE FUNCTION principal.issue_employee_no() RETURNS trigger
    LANGUAGE plpgsql
    AS $_$
declare
    head text;
    tail text;
begin
    -- 這一種的前綴與補零，一律八碼：組織＝99＋兩碼＋0000，角色＝所屬組織的前四碼＋兩碼＋00，人員＝所持第一個角色的前六碼＋兩碼。
    select v.head, v.tail
      into head, tail
      from (values ('organization', '99', '0000'),
                   ('role', left(new.parent_nos[1], 4), '00'),
                   ('user', left(new.parent_nos[1], 6), '')) as v(type, head, tail)
     where v.type = new.type;

    -- 同一個上層同時只發一個號，兩筆同時新增不會拿到同一號。
    perform pg_advisory_xact_lock(hashtext(head));

    -- 這一層的兩碼：同一個上層底下已發過的最大號＋1，後面補零到八碼。
    select head || lpad((coalesce(max(substr(s.employee_no, length(head) + 1, 2)::integer), 0) + 1)::text, 2, '0') || tail
      into new.employee_no
      from principal.principal as s
     where s.type = new.type
       and s.employee_no ~ ('^' || head || '[0-9]{2}' || tail || '$');

    return new;
end $_$;

COMMENT ON FUNCTION principal.issue_employee_no() IS '新增組織、角色、人員時接成 AD，一律八碼：組織＝99＋兩碼＋0000，角色＝所屬組織的前四碼＋兩碼＋00，人員＝所持第一個角色的前六碼＋兩碼；兩碼取同一上層底下已發過的最大號＋1。';

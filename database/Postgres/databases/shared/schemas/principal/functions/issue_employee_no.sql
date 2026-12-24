-- 發 AD：人員、角色、組織新增時給它一個 AD
CREATE OR REPLACE FUNCTION principal.issue_employee_no() RETURNS trigger
    LANGUAGE plpgsql
    AS $_$
declare
    head text;
    digits text;
    tail text;
begin
    select v.head, v.digits, v.tail
      into head, digits, tail
      from (values ('organization', '99', '[0-9]{2}|00[0-9]{4,}', '0000'),
                   ('role', left(new.parent_nos[1], -4), '[0-9]{2}|00[0-9]{4,}', '00'),
                   ('user', left(new.parent_nos[1], -2), '[0-9]{2,}', '')) as v(type, head, digits, tail)
     where v.type = new.type;

    perform pg_advisory_xact_lock(hashtext(head));

    select head || case when n.next < 10 then '0' || n.next when n.next < 100 or new.type = 'user' then n.next::text else '00' || lpad(n.next::text, greatest(4, length(n.next::text)), '0') end || tail
      into new.employee_no
      from (select coalesce(max(substring(s.employee_no from '^' || head || '(' || digits || ')' || tail || '$')::integer), 0) + 1 as next
              from principal.principal as s
             where s.type = new.type) as n;

    return new;
end $_$;

COMMENT ON FUNCTION principal.issue_employee_no() IS '新增組織、角色、人員時接成 AD：組織＝99＋兩碼＋0000，角色＝所屬組織去掉最後的 0000＋兩碼＋00，人員＝所持第一個角色去掉最後的 00＋兩碼；號碼取同一上層底下已發過的最大號＋1；從第 100 個起，組織、角色的兩碼換成 00＋四碼，人員是三碼。';

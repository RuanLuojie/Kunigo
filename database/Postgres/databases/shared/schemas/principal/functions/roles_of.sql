-- 一位人員的角色：讓紀錄寫出是什麼角色的人做的
CREATE OR REPLACE FUNCTION principal.roles_of(who text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT principal.names_of(p.parent_nos) FROM principal.principal AS p WHERE (p.employee_no)::text = roles_of.who;
$$;

COMMENT ON FUNCTION principal.roles_of(text) IS '人員 who（AD）的角色名稱，好幾個用「、」接；沒有這位是空的。';

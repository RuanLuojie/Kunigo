-- 管理員：設好密碼、沒停用沒刪除、能改角色的每一位
CREATE OR REPLACE FUNCTION principal.admins() RETURNS TABLE(employee_no text, name text, email text)
    LANGUAGE sql STABLE
    AS $$
    SELECT (u.employee_no)::text, (u.name)::text, (u.email)::text
      FROM principal.principal AS u
     WHERE (u.type)::text = 'user' AND u.password_hash IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = (u.employee_no)::text)
       AND asset_registry.can_press(u.id, 'Org/Roles.edit');
$$;

COMMENT ON FUNCTION principal.admins() IS '登得進來、改得了角色的人員，一位一列：設好密碼、沒停用沒刪除、能按角色頁「修改」。';

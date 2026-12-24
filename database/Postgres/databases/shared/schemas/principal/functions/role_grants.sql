-- 每一個角色的授權：角色自己和它所在的部門一路往上，每一個主體給了哪些功能
CREATE OR REPLACE FUNCTION principal.role_grants() RETURNS TABLE(role_no text, role_name text, hop integer, holder_name text, code text)
    LANGUAGE sql STABLE
    AS $$
    WITH RECURSIVE alive AS (
        SELECT (s.employee_no)::text AS no, (s.type)::text AS type, (s.name)::text AS name, s.parent_nos[1] AS parent_no, s.asset_codes
          FROM principal.principal AS s
         WHERE (s.type)::text IN ('role', 'organization')
           AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = (s.employee_no)::text)
    ), holder AS (
        SELECT r.no AS role_no, r.name AS role_name, 0 AS hop, r.name, r.parent_no, r.asset_codes FROM alive AS r WHERE r.type = 'role'
        UNION ALL
        SELECT h.role_no, h.role_name, h.hop + 1, o.name, o.parent_no, o.asset_codes
          FROM holder AS h
          JOIN alive AS o ON o.no = h.parent_no AND o.type = 'organization'
         WHERE h.hop < 20
    )
    SELECT h.role_no, h.role_name, h.hop, h.name, c.code
      FROM holder AS h
      LEFT JOIN LATERAL unnest(h.asset_codes) AS c(code) ON true;
$$;

COMMENT ON FUNCTION principal.role_grants() IS '每一個角色身上的授權，一個主體給的一項功能一列：hop 是 0 的是角色自己給的，1 是它的部門，再往上一層加 1；holder_name 是給的那個主體的名稱；code 是功能的代碼，開頭「-」的是不能按的按鈕，沒有給功能的主體也有一列、code 是空的。停用、刪除的角色和部門不算，也不再往上找。';

-- 一位人員身上的授權：他自己、他的角色、角色所在的組織一路往上，每一個主體給了哪些功能
CREATE OR REPLACE FUNCTION principal.grants_of(account integer) RETURNS TABLE(holder_no text, code text)
    LANGUAGE sql STABLE
    AS $$
    WITH RECURSIVE holder AS (
        SELECT (u.employee_no)::text AS no FROM principal.principal AS u WHERE (u.type)::text = 'user' AND u.id = grants_of.account
        UNION
        SELECT n.no
          FROM holder AS h
          JOIN principal.principal AS s ON (s.employee_no)::text = h.no
           AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = (s.employee_no)::text)
         CROSS JOIN LATERAL unnest(s.parent_nos) AS n(no)
    )
    SELECT h.no, c.code
      FROM holder AS h
      JOIN principal.principal AS s ON (s.employee_no)::text = h.no
       AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = (s.employee_no)::text)
     CROSS JOIN LATERAL unnest(s.asset_codes) AS c(code);
$$;

COMMENT ON FUNCTION principal.grants_of(integer) IS '帳號編號是 account 的那一位身上的授權，一個主體給的一項功能一列：holder_no 是給的那個主體（他自己、角色、組織）的 AD，code 是功能的代碼，開頭「-」的是那個主體不能按的按鈕。停用、刪除的主體不算，也不再往上找。';

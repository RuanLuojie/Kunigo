-- 一位人員拿到的授權：他自己、他的角色、角色所在的組織一路往上拿到的功能，連同底下的每一項
CREATE OR REPLACE FUNCTION asset_registry.granted_to(account integer) RETURNS TABLE(code text, is_given boolean)
    LANGUAGE sql STABLE
    AS $$
    WITH RECURSIVE asset AS (
        SELECT e.code, e.parent_code, e.is_public FROM asset_registry.entry() AS e WHERE e.is_active AND e.code IS NOT NULL
    ), held AS (
        SELECT g.holder_no AS no, g.code FROM principal.grants_of(granted_to.account) AS g
    ), given AS (
        SELECT h.no, h.code FROM held AS h WHERE h.code NOT LIKE '-%'
        UNION
        SELECT NULL::text, a.code FROM asset AS a WHERE a.is_public
    ), covered AS (
        SELECT g.no, a.code FROM given AS g JOIN asset AS a ON a.code = g.code
        UNION
        SELECT c.no, a.code
          FROM covered AS c
          JOIN asset AS a ON a.parent_code = c.code
         WHERE NOT EXISTS (SELECT 1 FROM held AS b WHERE b.no = c.no AND b.code = '-' || a.code)
    ), reach AS (
        SELECT c.code FROM covered AS c
        UNION
        SELECT a.parent_code FROM reach AS r JOIN asset AS a ON a.code = r.code AND a.parent_code IS NOT NULL
    )
    SELECT r.code, EXISTS (SELECT 1 FROM given AS g WHERE g.code = r.code) FROM reach AS r;
$$;

COMMENT ON FUNCTION asset_registry.granted_to(integer) IS '帳號編號是 account 的那一位拿得到的每一項啟用中功能的代碼；0 是沒登入的人，只有公開的。拿到一個目錄就拿到底下每一項，扣掉同一個主體「不能按的按鈕」；拿到一項，它的上一層也看得到。is_given 是直接給的（不是跟著上一層來的）。停用、刪除的角色和組織不算；停用、刪除的人員由呼叫的一方先排除。';

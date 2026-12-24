-- 誰能用：管理員在目錄管理讓一個角色能用、不能再用一個畫面
CREATE OR REPLACE FUNCTION principal.give_asset(role_no text, page integer, given boolean) RETURNS text
    LANGUAGE sql
    AS $$
    UPDATE principal.principal AS p
       SET asset_codes = ARRAY(SELECT c.code FROM unnest(p.asset_codes) WITH ORDINALITY AS c(code, seat) WHERE c.code IS DISTINCT FROM (a.code)::text AND split_part(c.code, '.', 1) IS DISTINCT FROM '-' || (a.code)::text ORDER BY c.seat)
                         || CASE WHEN give_asset.given THEN ARRAY[COALESCE((a.code)::text, '')] ELSE '{}'::text[] END
      FROM asset_registry.asset_registry AS a
     WHERE a.id = give_asset.page AND (a.type)::text <> 'component' AND (p.type)::text = 'role' AND (p.employee_no)::text = give_asset.role_no
    RETURNING (p.name)::text;
$$;

COMMENT ON FUNCTION principal.give_asset(text, integer, boolean) IS '編號是 page 的畫面給 AD 是 role_no 的角色（given，裡面的按鈕全部能按），或拿掉；只動這一個畫面，那個角色其他的功能照舊。回角色的名稱，角色或畫面不在了是空的。站台直接叫。';

GRANT EXECUTE ON FUNCTION principal.give_asset(text, integer, boolean) TO kunigo;

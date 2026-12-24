-- 能不能按：一位人員拿到的功能裡有沒有這一顆按鈕或這一個畫面
CREATE OR REPLACE FUNCTION asset_registry.can_press(account integer, address text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM asset_registry.granted_to(can_press.account) AS g
                     JOIN asset_registry.entry() AS e ON e.code = g.code
                    WHERE (e.url)::text = can_press.address);
$$;

COMMENT ON FUNCTION asset_registry.can_press(integer, text) IS '帳號編號是 account 的那一位，拿不拿得到網址是 address 的畫面（例：Org/Roles）或按鈕（例：Org/Roles.edit）；停用、刪除的人員由呼叫的一方先排除。';

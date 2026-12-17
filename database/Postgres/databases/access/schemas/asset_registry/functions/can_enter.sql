-- 站台每個請求問一次：這個人能不能進這個網址（控制器加動作）
-- 不是控制器的動作（靜態檔、首頁轉址這類）：都能進
-- 沒登入（帳號編號 0）：只有目錄裡登記、而且公開的那一項能進
-- 登入了：目錄登記了這個網址，照那一項；沒登記，照同一支控制器底下有沒有任何一頁他看得到；控制器也沒登記，能進
CREATE FUNCTION asset_registry.can_enter(account_id integer, controller text, action text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE
        WHEN coalesce(can_enter.controller, '') = '' THEN true
        WHEN can_enter.account_id = 0 THEN coalesce((SELECT g.granted FROM asset_registry.vw_grant AS g
                                             WHERE g.account_id = 0 AND (g.type)::text = 'asset' AND (g.url)::text = can_enter.controller || '/' || can_enter.action
                                             LIMIT 1), false)
        ELSE coalesce((SELECT g.granted FROM asset_registry.vw_grant AS g
                        WHERE g.account_id = can_enter.account_id
                          AND (((g.type)::text = 'asset' AND (g.url)::text = can_enter.controller || '/' || can_enter.action) OR ((g.type)::text = 'controller' AND (g.url)::text = can_enter.controller))
                        ORDER BY g.type
                        LIMIT 1), true)
    END;
$$;

COMMENT ON FUNCTION asset_registry.can_enter(integer, text, text) IS '這個人能不能進這個網址：不是控制器的動作都能進；沒登入只有公開的那一項能進；登入了照目錄登記的那一項，沒登記照同一支控制器底下有沒有他看得到的頁，都沒登記能進。';

GRANT EXECUTE ON FUNCTION asset_registry.can_enter(integer, text, text) TO kunigo;

-- 能不能進：站台每個請求問登入的那一位（連線設定 app.account_id）能不能進這個網址（控制器加動作）
CREATE OR REPLACE FUNCTION asset_registry.can_enter(controller text, action text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE
        WHEN coalesce(can_enter.controller, '') = '' THEN true
        WHEN NULLIF(current_setting('app.account_id', true), '') IS NULL THEN coalesce((SELECT g.granted FROM asset_registry.vw_asset_registry AS g
                                             WHERE (g.type)::text = 'asset' AND (g.url)::text = can_enter.controller || '/' || can_enter.action
                                             LIMIT 1), false)
        ELSE coalesce((SELECT g.granted FROM asset_registry.vw_asset_registry AS g
                        WHERE ((g.type)::text = 'asset' AND (g.url)::text = can_enter.controller || '/' || can_enter.action) OR ((g.type)::text = 'controller' AND (g.url)::text = can_enter.controller)
                        ORDER BY g.type
                        LIMIT 1), true)
    END;
$$;

COMMENT ON FUNCTION asset_registry.can_enter(text, text) IS '登入的那一位（連線設定 app.account_id）能不能進這個網址：不是控制器的動作都能進；沒登入只有公開的那一項能進；登入了照目錄登記的那一項，沒登記照同一支控制器底下有沒有他看得到的頁，都沒登記能進。';

GRANT EXECUTE ON FUNCTION asset_registry.can_enter(text, text) TO kunigo;

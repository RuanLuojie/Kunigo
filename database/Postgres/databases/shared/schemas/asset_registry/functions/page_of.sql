-- 動作在哪一個畫面：一支控制器的動作算哪一個畫面的，按鈕照它找
CREATE OR REPLACE FUNCTION asset_registry.page_of(controller text, action text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE((SELECT (p.url)::text FROM asset_registry.asset_registry AS p
                      WHERE (p.type)::text = 'page' AND p.is_active AND lower((p.url)::text) = lower(page_of.controller || '/' || page_of.action)),
                    page_of.controller || '/Index');
$$;

COMMENT ON FUNCTION asset_registry.page_of(text, text) IS '控制器的一個動作在哪一個畫面：目錄登記了「控制器/動作」的就是它，沒有的是那支控制器的 Index。asset_registry.denied、asset_registry.refused 用。';

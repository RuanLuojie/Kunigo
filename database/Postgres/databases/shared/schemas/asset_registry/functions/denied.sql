-- 不能按的按鈕：登入的那一位在一個畫面不能按哪幾顆，畫面照它不畫
CREATE OR REPLACE FUNCTION asset_registry.denied(controller text, action text) RETURNS SETOF text
    LANGUAGE sql STABLE
    AS $$
    SELECT (v.part)::text
      FROM asset_registry.vw_asset_registry AS v
     WHERE (v.type)::text = 'asset' AND (v.asset_type)::text = 'component' AND NOT v.granted
       AND lower((v.page_url)::text) = lower(asset_registry.page_of(denied.controller, denied.action));
$$;

COMMENT ON FUNCTION asset_registry.denied(text, text) IS '登入的那一位（連線設定 app.account_id）在控制器這個動作的畫面上不能按的按鈕，一顆一列，是按鈕的代號；都能按是沒有列。';

GRANT EXECUTE ON FUNCTION asset_registry.denied(text, text) TO kunigo;

-- 不能按的按鈕名稱：一串不能按的按鈕代碼換成「畫面的按鈕」，給紀錄和畫面看
CREATE OR REPLACE FUNCTION asset_registry.barred_names(codes text[]) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT string_agg((g.title)::text || '的' || (b.title)::text, '、' ORDER BY g.sort_order, (g.code)::text, b.sort_order)
      FROM unnest(codes) AS c(code)
      JOIN asset_registry.asset_registry AS g ON (g.type)::text = 'page' AND (g.code)::text = split_part(substr(c.code, 2), '.', 1)
      JOIN asset_registry.asset_registry AS b ON (b.type)::text = 'component' AND lower((b.url)::text) = lower((g.url)::text || '.' || split_part(c.code, '.', 2))
     WHERE c.code LIKE '-%';
$$;

COMMENT ON FUNCTION asset_registry.barred_names(text[]) IS '把一串功能代碼裡不能按的按鈕換成「畫面的按鈕」，用「、」接起來；一個都沒有是空的。';

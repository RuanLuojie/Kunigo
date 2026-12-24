-- 功能名稱：一串功能代碼照功能選單的順序換成名稱，給紀錄和畫面看
CREATE OR REPLACE FUNCTION asset_registry.asset_names(codes text[]) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT string_agg(COALESCE((a.title)::text, c.code), '、' ORDER BY a.sort_order, c.seat)
      FROM unnest(codes) WITH ORDINALITY AS c(code, seat)
      LEFT JOIN asset_registry.asset_registry AS a ON (a.code)::text = c.code
     WHERE c.code NOT LIKE '-%';
$$;

COMMENT ON FUNCTION asset_registry.asset_names(text[]) IS '把一串功能代碼換成功能的名稱，用「、」接起來；一個都沒有是空的。';

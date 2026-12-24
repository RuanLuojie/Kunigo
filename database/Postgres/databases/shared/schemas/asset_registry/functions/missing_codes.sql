-- 目錄裡沒有的代碼：讓給授權的地方擋下打錯、已經移除的功能
CREATE OR REPLACE FUNCTION asset_registry.missing_codes(codes text[]) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT string_agg(c.code, '、' ORDER BY c.seat)
      FROM unnest(codes) WITH ORDINALITY AS c(code, seat)
     WHERE NOT EXISTS (SELECT 1 FROM asset_registry.asset_registry AS a WHERE (a.code)::text = CASE WHEN c.code LIKE '-%' THEN split_part(substr(c.code, 2), '.', 1) ELSE c.code END);
$$;

COMMENT ON FUNCTION asset_registry.missing_codes(text[]) IS '一串功能代碼裡，功能目錄沒有的那幾個，照給的順序用「、」接起來；不能按的按鈕（「-」開頭）看它的畫面在不在；都有是空的。';

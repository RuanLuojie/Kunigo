-- 報價單哪裡填錯：讓開報價單的人看到是哪一格、要填什麼
CREATE OR REPLACE FUNCTION quotation.sheet_faults(p_items jsonb, p_valid_until date, p_template_id bigint) RETURNS TABLE(field text, message text)
    LANGUAGE sql STABLE
    AS $$
    SELECT 'template_id', CASE WHEN count(*) = 0 THEN '還沒有合約範本，請管理員在「合約範本」放一份' ELSE '要選合約範本' END
      FROM contract.vw_contract t WHERE t.type = 'template' HAVING count(*) = 0 OR count(*) > 1 AND bool_or(t.id = p_template_id) IS NOT TRUE
    UNION ALL
    SELECT 'items', CASE WHEN count(*) = 0 THEN '至少要有一項' ELSE '最多 100 項' END
      FROM jsonb_array_elements(COALESCE(p_items, '[]'::jsonb)) HAVING count(*) NOT BETWEEN 1 AND 100
    UNION ALL
    (SELECT 'items.' || (e.n - 1) || '.' || c.key, '第 ' || e.n || ' 項的' || c.message
      FROM jsonb_array_elements(COALESCE(p_items, '[]'::jsonb)) WITH ORDINALITY AS e(item, n)
      CROSS JOIN LATERAL (VALUES
           (1, 'name', '名稱要 1–200 個字', char_length(btrim(COALESCE(e.item ->> 'name', ''), E' \t\r\n')) BETWEEN 1 AND 200),
           (2, 'quantity', '數量要是 1 到 1000000 的整數', CASE WHEN btrim(e.item ->> 'quantity') ~ '^[0-9]{1,7}$' THEN (e.item ->> 'quantity')::bigint BETWEEN 1 AND 1000000 ELSE false END),
           (3, 'price', '單價要是 0 到 1000000000 的整數', CASE WHEN btrim(e.item ->> 'price') ~ '^[0-9]{1,10}$' THEN (e.item ->> 'price')::bigint <= 1000000000 ELSE false END)) AS c(seat, key, message, fine)
     WHERE NOT c.fine ORDER BY e.n, c.seat)
    UNION ALL
    SELECT 'valid_until', w.message
      FROM (SELECT CASE WHEN p_valid_until IS NULL THEN '要填有效期限' WHEN p_valid_until < (now() AT TIME ZONE (SELECT brand.time_zone()))::date THEN '有效期限不能早於今天' END AS message) AS w WHERE w.message IS NOT NULL;
$$;

COMMENT ON FUNCTION quotation.sheet_faults(jsonb, date, bigint) IS '一張報價單的每一項、有效期限、合約範本填錯的地方，一個錯一列，都對是沒有列：field 是哪一格（items.<第幾項，從 0 開始>.<name、quantity、price>、items、valid_until、template_id），message 是給使用者看的字。只有一份範本時不用選。';

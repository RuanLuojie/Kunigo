-- 申請表單哪裡沒填：讓客戶看到是哪一格、要填什麼
CREATE OR REPLACE FUNCTION quotation.apply_faults(p_file_id bigint, p_answers jsonb) RETURNS TABLE(field text, message text)
    LANGUAGE sql STABLE
    AS $$
    SELECT a.name, CASE WHEN a.said = '' THEN '要填「' || a.name || '」' ELSE '「' || a.name || '」最多 200 個字' END
      FROM (SELECT e.name, btrim(COALESCE(p_answers ->> e.name, ''), E' \t\r\n') AS said, e.n
              FROM contract.vw_contract f CROSS JOIN LATERAL unnest(f.asks) WITH ORDINALITY AS e(name, n)
             WHERE f.type = 'file' AND f.id = p_file_id) AS a
     WHERE char_length(a.said) NOT BETWEEN 1 AND 200 ORDER BY a.n;
$$;

COMMENT ON FUNCTION quotation.apply_faults(bigint, jsonb) IS '客戶在申請表單沒填好的地方，一個錯一列，都填好是沒有列：p_file_id 是那張報價單用的範本檔，field 是那一格的名稱，message 是給客戶看的字。';

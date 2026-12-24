-- 分出範本的欄位：讓放範本的人看到系統帶哪些、客戶填哪些、哪些寫錯了
CREATE OR REPLACE FUNCTION contract.sort_fields(p_fields jsonb) RETURNS TABLE(asks_text text, asks jsonb, whole_text text, each_text text, wrong text)
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE(string_agg(substr(f.name, 5), '、' ORDER BY f.n) FILTER (WHERE f.asked), '沒有'),
           COALESCE(jsonb_agg(substr(f.name, 5) ORDER BY f.n) FILTER (WHERE f.asked), '[]'::jsonb),
           COALESCE(string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE k.kind = 'whole'), '沒有'),
           COALESCE(string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE k.kind = 'each'), '沒有'),
           CASE WHEN p_fields IS NULL THEN '要放 Word 檔（.docx）' ELSE concat_ws('；',
               '這幾個欄位不認得：' || string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE NOT f.broken AND NOT f.asked AND k.name IS NULL),
               '這幾個地方的 {{ 和 }} 沒有成對：' || string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE f.broken),
               '這幾個欄位要寫在表格裡：' || string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE k.kind = 'each' AND NOT f.in_row),
               '客戶填的名稱最多 50 個字：' || string_agg(f.name, '、' ORDER BY f.n) FILTER (WHERE f.asked AND char_length(f.name) > 54)) END
      FROM (SELECT e.name, e.broken, NOT e.broken AND e.name ~ '^客戶填：.' AS asked, bool_and(e.in_row) AS in_row, min(e.n) AS n
              FROM (SELECT x.item ->> 'name' AS name, COALESCE((x.item ->> 'broken')::boolean, false) AS broken, COALESCE((x.item ->> 'in_row')::boolean, false) AS in_row, x.n
                      FROM jsonb_array_elements(p_fields) WITH ORDINALITY AS x(item, n)) AS e
             GROUP BY 1, 2) AS f
      LEFT JOIN contract.known_fields() AS k ON k.name = f.name AND NOT f.broken;
$$;

COMMENT ON FUNCTION contract.sort_fields(jsonb) IS '檔裡讀到的欄位（格式同 contract.fields）照出現的順序分成客戶填寫欄位（asks）、系統帶的（whole_text）、每一項的（each_text），一種都沒有的寫「沒有」；wrong 是不能放上去的原因：不是 Word 檔（p_fields 是空的）、不認得的欄位、沒成對的 {{ }}、每一項的欄位沒寫在表格裡、客戶填的名稱太長，都對是空字串。';

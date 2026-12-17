-- 紀錄裡一個欄位的值換成給人看的字：存 AD 的欄位（parent_nos、manager_nos）換成名稱，功能代碼換成功能的名稱（asset_codes）、不能按的按鈕的名稱（barred_codes），其他照原本的字
CREATE FUNCTION principal.change_value(key text, value jsonb) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE
               WHEN value IS NULL OR jsonb_typeof(value) = 'null' THEN ''
               WHEN key IN ('parent_nos', 'manager_nos') THEN principal.names_of(ARRAY(SELECT jsonb_array_elements_text(value)))
               WHEN key = 'asset_codes' THEN principal.asset_names(ARRAY(SELECT jsonb_array_elements_text(value)))
               WHEN key = 'barred_codes' THEN principal.barred_names(ARRAY(SELECT jsonb_array_elements_text(value)))
               ELSE value #>> '{}'
           END;
$$;

COMMENT ON FUNCTION principal.change_value(text, jsonb) IS '紀錄裡一個欄位的值換成給人看的字：AD 換成名稱，功能代碼換成功能的名稱。';

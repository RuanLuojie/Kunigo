-- 紀錄的值：紀錄裡一個欄位的值換成給人看的字（AD 換名稱、功能代碼換功能名稱）
CREATE OR REPLACE FUNCTION principal.change_value(key text, value jsonb) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE
               WHEN value IS NULL OR jsonb_typeof(value) = 'null' THEN ''
               WHEN key IN ('parent_nos', 'manager_nos') THEN principal.names_of(ARRAY(SELECT jsonb_array_elements_text(value)))
               WHEN key = 'asset_codes' THEN asset_registry.asset_names(ARRAY(SELECT jsonb_array_elements_text(value)))
               WHEN key = 'barred_codes' THEN asset_registry.barred_names(ARRAY(SELECT jsonb_array_elements_text(value)))
               ELSE value #>> '{}'
           END;
$$;

COMMENT ON FUNCTION principal.change_value(text, jsonb) IS '紀錄裡一個欄位的值換成給人看的字：AD 換成名稱，功能代碼換成功能的名稱。';

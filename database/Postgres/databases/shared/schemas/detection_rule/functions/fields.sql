-- 條件可用欄位：事件紀錄的欄位名和它是什麼，讓存規則時檢查、寫條件的人找得到
CREATE OR REPLACE FUNCTION detection_rule.fields() RETURNS TABLE(field text, note text)
    LANGUAGE sql STABLE
    AS $$
    SELECT (a.attname)::text, btrim((regexp_match(regexp_replace(col_description(a.attrelid, a.attnum), '^(\s*\[[^\]]*\])+\s*', ''), '^[^。：；（＝]+'))[1])
      FROM pg_catalog.pg_attribute AS a
     WHERE a.attrelid = 'event_log.event_log'::regclass AND a.attnum > 0 AND NOT a.attisdropped
       AND a.attname NOT IN ('id', 'notice_token', 'matched', 'account_id', 'created_at', 'updated_at')
     ORDER BY a.attnum;
$$;

COMMENT ON FUNCTION detection_rule.fields() IS '規則的條件能寫的每一個欄位：event_log 的欄位名，和它的說明最前面寫的名稱。編號、權杖、時刻這幾欄不能寫。';

GRANT EXECUTE ON FUNCTION detection_rule.fields() TO kunigo;

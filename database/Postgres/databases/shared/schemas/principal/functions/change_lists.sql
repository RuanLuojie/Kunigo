-- 清單只動改的那幾筆：兩個人同時改同一個主體的授權、角色、負責人，後存的不蓋掉先存的
CREATE OR REPLACE FUNCTION principal.change_lists() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    seen_parents text[] := ARRAY(SELECT jsonb_array_elements_text(NEW.seen -> 'parent_nos'));
BEGIN
    NEW.asset_codes := public.merge_list(OLD.asset_codes, ARRAY(SELECT jsonb_array_elements_text(NEW.seen -> 'asset_codes')), NEW.asset_codes);
    NEW.manager_nos := public.merge_list(OLD.manager_nos, ARRAY(SELECT jsonb_array_elements_text(NEW.seen -> 'manager_nos')), NEW.manager_nos);
    NEW.parent_nos := (CASE WHEN NEW.parent_nos[1] IS DISTINCT FROM seen_parents[1] THEN NEW.parent_nos[1:1] ELSE OLD.parent_nos[1:1] END)
                      || public.merge_list(OLD.parent_nos[2:], seen_parents[2:], NEW.parent_nos[2:]);
    NEW.seen := NULL;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.change_lists() IS '修改一個主體、帶了 seen（改的人打開時看到的清單）時，最先做（觸發器 change_lists）：asset_codes、manager_nos、parent_nos 只加他加的、只拿掉他拿掉的，別人剛改的還在；parent_nos 的第一個（主要角色、所屬部門）是單獨一格，他換了才換。沒帶 seen 的照送來的整張寫。';

-- 規則的檢查：條件拆得開、每一格填得對才存，沒說要做什麼的就是擋
CREATE OR REPLACE FUNCTION detection_rule.check_rule() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    fault text;
BEGIN
    NEW.title := btrim(NEW.title);
    NEW.condition := btrim(NEW.condition);
    BEGIN
        NEW.parsed := detection_rule.parse(NEW.condition);
    EXCEPTION WHEN raise_exception THEN
        fault := SQLERRM;
    END;
    NEW.blocks := NEW.blocks OR NEW.notice_code IS NULL;
    IF TG_OP = 'UPDATE' AND NEW.group_by IS DISTINCT FROM OLD.group_by AND NEW.block_by IS NOT DISTINCT FROM OLD.block_by THEN
        NEW.block_by := NULL;
        NEW.own_count := NULL;
    END IF;
    NEW.new_device_only := NEW.new_device_only AND NEW.group_by IN ('account', 'target', 'email_domain');
    IF NEW.group_by = 'network' AND NEW.ipv4_prefix IS NULL AND NEW.ipv6_prefix IS NULL THEN
        NEW.ipv4_prefix := 24;
        NEW.ipv6_prefix := 64;
    END IF;
    PERFORM public.refuse(
        CASE WHEN char_length(NEW.title) BETWEEN 1 AND 50 IS NOT TRUE THEN '規則名稱要 1–50 個字' END,
        fault,
        CASE WHEN NEW.window_seconds BETWEEN 1 AND 2592000 IS NOT TRUE THEN '統計時間要是 1 秒到 30 天' END,
        CASE WHEN NEW.max_count >= 1 IS NOT TRUE THEN '觸發次數要是 1 以上的整數' END,
        CASE WHEN NOT EXISTS (SELECT 1 FROM detection_rule.choices() AS c WHERE c.kind = 'group' AND c.code = NEW.group_by) OR (NEW.group_by = 'asn' AND NEW.block_by IS NULL) THEN '要選封鎖對象' END,
        CASE WHEN NEW.hold_seconds < 1 THEN '封鎖時間要是 1 秒以上' END,
        CASE WHEN NEW.notice_code IS NOT NULL AND NOT EXISTS (SELECT 1 FROM detection_rule.choices() AS c WHERE c.kind = 'letter' AND c.code = NEW.notice_code) THEN '要選通知信範本' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION detection_rule.check_rule() IS '規則寫進來之前（觸發器 detection_rule_check）：拆好條件、補齊沒寫的，擋和寄信都沒有的變成擋；換了封鎖對象的，原本「擋其中的哪幾個 IP」跟著拿掉；填錯的一次說完，存不進去。';

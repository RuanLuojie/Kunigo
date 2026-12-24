-- 註冊用信箱的規則：開、改、刪一個註冊用信箱能不能做
CREATE OR REPLACE FUNCTION address.check_mailbox() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    live boolean := EXISTS (SELECT 1 FROM address.vw_address v WHERE v.type = 'mailbox' AND CASE WHEN TG_OP = 'INSERT' THEN v.domain = NEW.domain AND v.local_part = NEW.local_part ELSE v.id = OLD.id END);
BEGIN
    PERFORM public.refuse(CASE WHEN (TG_OP = 'UPDATE' OR NEW.type = 'mailbox_delete') AND NOT live THEN '這個信箱已經不存在，重新整理後再看' END);
    IF NEW.type = 'mailbox_delete' THEN
        RETURN NEW;
    END IF;

    NEW.note := btrim(NEW.note);
    PERFORM public.refuse(
        CASE WHEN NEW.local_part ~ '^[a-z0-9-]([a-z0-9.-]{0,62}[a-z0-9-])?$' IS NOT TRUE THEN '信箱名稱要 1–64 個小寫英文字母、數字、點、減號' END,
        CASE WHEN split_part(NEW.domain, '.', 1) !~ '^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$' THEN '子網域要 1–63 個小寫英文字母、數字、減號' END,
        CASE WHEN NEW.domain !~ '^[^.]*\.([a-z0-9-]+\.)+[a-z0-9-]+$' THEN '要選網域' END,
        CASE WHEN NOT EXISTS (SELECT 1 FROM address.vw_address v WHERE v.type = 'person' AND v.employee_no = NEW.employee_no) THEN '要選使用人' END,
        CASE WHEN COALESCE(char_length(NEW.note), 0) NOT BETWEEN 1 AND 100 THEN '用途要 1–100 個字' END,
        CASE WHEN TG_OP = 'INSERT' AND (live OR EXISTS (SELECT 1 FROM address.address d WHERE d.type = 'mailbox_delete' AND d.domain = NEW.domain AND d.local_part = NEW.local_part AND d.created_at > now() - make_interval(secs => public.undo_seconds()))) THEN '這個信箱已經有人用了' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION address.check_mailbox() IS '開、改、刪一個註冊用信箱之前（觸發器 address_check_mailbox）：不能寫的擋下，錯誤訊息是給使用者看的字；剛刪掉、還能復原的那 10 秒內，同一個信箱不能再開。';

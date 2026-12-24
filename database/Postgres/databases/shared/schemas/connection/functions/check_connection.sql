-- 連線的規則：沒送新的權杖就留著原本的，換新到一半又重新連接的，留重新連接的
CREATE OR REPLACE FUNCTION connection.check_connection() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.secret_plain := CASE WHEN NEW.type = 'grant' THEN NULLIF(btrim(NEW.secret_plain), '') END;
    NEW.refresh_plain := CASE WHEN NEW.type = 'grant' THEN NULLIF(btrim(NEW.refresh_plain), '') END;
    IF TG_OP = 'UPDATE' THEN
        PERFORM public.refuse(
            CASE WHEN NEW.linked_at < OLD.linked_at THEN '這份授權已經重新連接過' END);
        NEW.secret := OLD.secret;
        NEW.refresh := OLD.refresh;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION connection.check_connection() IS '連線寫進來之前（觸發器 connection_check）：secret_plain、refresh_plain 空的是不更換；換新到一半管理員又重新連接，換到的那一份存不進來。';

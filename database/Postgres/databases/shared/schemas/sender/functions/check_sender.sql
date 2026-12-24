-- 寄件服務的規則：啟用的寄件服務要填齊才存得進去，停用的可以還沒填完；沒送新的密碼或權杖就留著原本的；換新到一半又重新連接的，留重新連接的
CREATE OR REPLACE FUNCTION sender.check_sender() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    smtp boolean := NEW.type = 'smtp';
    held boolean := NEW.type = 'grant';
BEGIN
    NEW.name := btrim(NEW.name);
    NEW.host := CASE WHEN smtp THEN NULLIF(btrim(NEW.host), '') END;
    NEW.port := CASE WHEN smtp THEN NEW.port END;
    NEW.username := CASE WHEN smtp THEN NULLIF(btrim(NEW.username), '') END;
    NEW.secret_plain := CASE WHEN smtp OR held THEN NULLIF(btrim(NEW.secret_plain), '') END;
    NEW.refresh_plain := CASE WHEN held THEN NULLIF(btrim(NEW.refresh_plain), '') END;
    NEW.position := CASE WHEN NEW.type IN ('smtp', 'resend') THEN COALESCE(NEW.position, CASE WHEN TG_OP = 'UPDATE' THEN OLD.position END,
                                                                           (SELECT COALESCE(max(s.position), 0) + 1 FROM sender.sender AS s WHERE s.type IN ('smtp', 'resend'))) END;
    IF TG_OP = 'UPDATE' THEN
        PERFORM public.refuse(
            CASE WHEN held AND NEW.linked_at < OLD.linked_at THEN '這份授權已經重新連接過' END);
        NEW.secret := CASE WHEN NEW.type = OLD.type THEN OLD.secret END;
        NEW.refresh := OLD.refresh;
        DELETE FROM sender.sender AS g WHERE g.sender_id = NEW.id AND NEW.type = 'smtp';
    END IF;

    PERFORM public.refuse(
        CASE WHEN NEW.type IN ('smtp', 'resend') AND NEW.is_active AND COALESCE(NEW.name, '') = '' THEN '每一個寄件服務都要有名稱' END,
        CASE WHEN NEW.type NOT IN ('resend', 'smtp', 'grant', 'start', 'result') THEN '種類只能選 Resend 或 SMTP' END);
    PERFORM public.refuse(
        CASE WHEN smtp AND NEW.is_active AND NEW.host IS NULL THEN '「' || NEW.name || '」要填主機' END,
        CASE WHEN smtp AND (NEW.is_active OR NEW.port IS NOT NULL) AND NEW.port IN (587, 465) IS NOT TRUE THEN 'SMTP 的埠只能選 587 或 465' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION sender.check_sender() IS '寄件服務寫進來之前（觸發器 sender_check）：啟用的沒填齊、種類或埠不對就擋下，錯誤訊息是給使用者看的字；停用的可以還沒填完；主機、埠、帳號只有 SMTP 有；沒給順序的，新增的排最後、修改的照原本的；secret_plain、refresh_plain 空的是不更換，換了種類原本的密碼就不能用了、Resend 的授權跟著沒有；換新到一半管理員又重新連接，換到的那一份存不進來。';

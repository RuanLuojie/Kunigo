-- 寄件服務的紀錄：管理員新增、修改、移除、連接一個寄件服務，記一筆
CREATE OR REPLACE FUNCTION sender.log_sender() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    line record;
    changes jsonb;
BEGIN
    IF TG_OP = 'DELETE' THEN
        line := OLD;
    ELSE
        line := NEW;
    END IF;

    changes := CASE
        WHEN line.type = 'grant' THEN jsonb_build_array(jsonb_build_object(
            'name', (SELECT s.name FROM sender.sender AS s WHERE s.id = line.sender_id) || ' 的連接',
            'from', CASE WHEN TG_OP = 'INSERT' THEN '未連接' WHEN (SELECT r.outcome = 'refused' FROM sender.sender AS r WHERE r.type = 'result' AND r.sender_id = OLD.sender_id AND r.created_at > OLD.linked_at ORDER BY r.attempt DESC LIMIT 1) THEN '要重新連接' ELSE '已連接' END,
            'to', CASE WHEN TG_OP = 'UPDATE' AND (SELECT r.outcome = 'refused' FROM sender.sender AS r WHERE r.type = 'result' AND r.sender_id = OLD.sender_id AND r.created_at > OLD.linked_at ORDER BY r.attempt DESC LIMIT 1) IS NOT TRUE THEN '重新連接' ELSE '已連接' END))
        WHEN TG_OP = 'DELETE' THEN jsonb_build_array(jsonb_build_object('name', '移除寄件服務', 'from', OLD.name, 'to', ''))
        WHEN TG_OP = 'INSERT' THEN jsonb_build_array(
            jsonb_build_object('name', '新增寄件服務', 'from', '', 'to', NEW.name),
            jsonb_build_object('name', NEW.name || ' 的密碼', 'from', '', 'to', CASE WHEN NEW.secret IS NOT NULL THEN '已更換' ELSE '' END))
        ELSE jsonb_build_array(
            jsonb_build_object('name', NEW.name || ' 的名稱', 'from', OLD.name, 'to', NEW.name),
            jsonb_build_object('name', NEW.name || ' 的種類', 'from', CASE OLD.type WHEN 'resend' THEN 'Resend' ELSE 'SMTP' END, 'to', CASE NEW.type WHEN 'resend' THEN 'Resend' ELSE 'SMTP' END),
            jsonb_build_object('name', NEW.name || ' 的主機', 'from', COALESCE(OLD.host, ''), 'to', COALESCE(NEW.host, '')),
            jsonb_build_object('name', NEW.name || ' 的埠', 'from', COALESCE((OLD.port)::text, ''), 'to', COALESCE((NEW.port)::text, '')),
            jsonb_build_object('name', NEW.name || ' 的帳號', 'from', COALESCE(OLD.username, ''), 'to', COALESCE(NEW.username, '')),
            jsonb_build_object('name', NEW.name || ' 的啟用', 'from', CASE WHEN OLD.is_active THEN '啟用' ELSE '停用' END, 'to', CASE WHEN NEW.is_active THEN '啟用' ELSE '停用' END),
            jsonb_build_object('name', NEW.name || ' 的密碼', 'from', '', 'to', CASE WHEN NEW.secret IS DISTINCT FROM OLD.secret THEN '已更換' ELSE '' END))
        END;

    PERFORM event_log.log_change('service', 'mail', '寄信', 'update', changes);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION sender.log_sender() IS '登入的人自己新增、修改、刪除一個寄件服務，或連接 Resend 時，在監控台設定的「寄信」記一筆紀錄：新增、移除了哪一個；名稱、種類、主機、埠、帳號、啟用各從什麼改成什麼；密碼只寫「已更換」；連接從什麼狀態變成什麼。';

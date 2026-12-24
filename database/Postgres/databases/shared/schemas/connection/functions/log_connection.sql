-- Cloudflare 設定的紀錄：管理員連接、停用、啟用 Cloudflare，記一筆
CREATE OR REPLACE FUNCTION connection.log_connection() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('service', 'cf', 'Cloudflare', 'update', CASE NEW.type
        WHEN 'grant' THEN jsonb_build_array(
            jsonb_build_object('name', '連接', 'from', CASE WHEN TG_OP = 'INSERT' THEN '未連接' WHEN (SELECT r.outcome = 'refused' FROM connection.connection AS r WHERE r.type = 'result' AND r.connection_id = OLD.connection_id AND r.created_at > OLD.linked_at ORDER BY r.attempt DESC LIMIT 1) THEN '要重新連接' ELSE '已連接' END,
                                               'to', CASE WHEN TG_OP = 'UPDATE' AND (SELECT r.outcome = 'refused' FROM connection.connection AS r WHERE r.type = 'result' AND r.connection_id = OLD.connection_id AND r.created_at > OLD.linked_at ORDER BY r.attempt DESC LIMIT 1) IS NOT TRUE THEN '重新連接' ELSE '已連接' END),
            jsonb_build_object('name', '帳號', 'from', CASE WHEN TG_OP = 'UPDATE' THEN COALESCE(OLD.cf_account_name, '') ELSE '' END, 'to', COALESCE(NEW.cf_account_name, '')))
        ELSE jsonb_build_array(
            jsonb_build_object('name', '啟用', 'from', CASE WHEN TG_OP = 'INSERT' THEN '' WHEN OLD.is_active THEN '啟用' ELSE '停用' END, 'to', CASE WHEN NEW.is_active THEN '啟用' ELSE '停用' END))
        END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION connection.log_connection() IS '登入的人自己連接、停用、啟用 Cloudflare 時，在監控台設定的「Cloudflare」記一筆紀錄：連接、帳號、啟用各從什麼改成什麼。';

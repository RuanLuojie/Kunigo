-- 公司資料的紀錄：管理員改公司資料，記一筆
CREATE OR REPLACE FUNCTION brand.log_brand() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('service', 'company', '公司', 'update', jsonb_build_array(
        jsonb_build_object('name', '公司名稱', 'from', COALESCE(OLD.name, ''), 'to', COALESCE(NEW.name, '')),
        jsonb_build_object('name', '公司網域', 'from', COALESCE(OLD.domain, ''), 'to', COALESCE(NEW.domain, '')),
        jsonb_build_object('name', '客服信箱', 'from', COALESCE(OLD.support_email, ''), 'to', COALESCE(NEW.support_email, '')),
        jsonb_build_object('name', '通知信的寄件人', 'from', COALESCE(OLD.sender, ''), 'to', COALESCE(NEW.sender, '')),
        jsonb_build_object('name', '站台網址', 'from', COALESCE(OLD.site, ''), 'to', COALESCE(NEW.site, '')),
        jsonb_build_object('name', '時區', 'from', OLD.time_zone, 'to', NEW.time_zone),
        jsonb_build_object('name', '閒置登出時間', 'from', (OLD.idle_minutes)::text, 'to', (NEW.idle_minutes)::text)));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION brand.log_brand() IS '登入的人自己改公司資料時，在監控台設定的「公司」記一筆紀錄：公司名稱、公司網域、客服信箱、通知信的寄件人、站台網址、時區、閒置登出時間各從什麼改成什麼。';

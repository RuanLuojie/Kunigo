-- 寫進一筆登入（login）、核准（approve）、登出所有裝置（logout_all）的那一刻，照實在 event 庫記一件事；寄不寄安全信由 event 庫的偵測規則決定。
-- 不靠站台，直接寫 SQL 也一樣：
--   login：照 vw_access 算好的那一張票記（login、login_failed、login_leaked、login_blocked、device_request、join_request）；
--          IP、國家、地點、瀏覽器識別字照這一筆登入的
--   approve：核准成了（那一張票放行）才記；核准者是加入碼或設定連結記 device_join，是另一台裝置記 device_add；
--            device 是被核准的那一張票，IP、國家、地點、瀏覽器識別字照那一張票登入時的
--   logout_all：記 logout_all，device 是這一筆的編號
-- 登入、核准的事件帶上那一張票的裝置名稱和「不是我」連結的權杖：event 庫排安全信時這一筆還沒寫定，從那一頭查不到。
CREATE FUNCTION access_key.log_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (NEW.type)::text = 'login' THEN
        INSERT INTO event_log.event_log (type, employee_no, target, device, ip_address, country, user_agent, ua_brands, ua_full_version, platform, platform_version, mobile, model, arch, bitness, city, region, region_code, postal_code, metro_code, continent, latitude, longitude, timezone, message, device_name, notice_token)
        SELECT v.audit_type, v.employee_no, NEW.email, NEW.code, NEW.ip_address, NEW.country, NEW.user_agent, NEW.ua_brands, NEW.ua_full_version, NEW.platform, NEW.platform_version, NEW.mobile, NEW.model, NEW.arch, NEW.bitness, NEW.city, NEW.region, NEW.region_code, NEW.postal_code, NEW.metro_code, NEW.continent, NEW.latitude, NEW.longitude, NEW.timezone,
               CASE WHEN (v.audit_type)::text = 'login_leaked' THEN (NEW.leaked)::text END,
               v.title, v.notice_token
          FROM access_key.vw_access v
         WHERE (v.type)::text = 'ticket' AND (v.code)::text = (NEW.code)::text AND v.audit_type IS NOT NULL
         LIMIT 1;
    ELSIF (NEW.type)::text = 'approve' THEN
        INSERT INTO event_log.event_log (type, employee_no, device, ip_address, country, user_agent, ua_brands, ua_full_version, platform, platform_version, mobile, model, arch, bitness, city, region, region_code, postal_code, metro_code, continent, latitude, longitude, timezone, device_name, notice_token)
        SELECT CASE WHEN EXISTS (SELECT 1 FROM access_key.access_key j WHERE (j.type)::text IN ('join_code', 'setup') AND (j.code)::text = (NEW.approved_by)::text)
                    THEN 'device_join' ELSE 'device_add' END,
               v.employee_no, v.code, l.ip_address, l.country, l.user_agent, l.ua_brands, l.ua_full_version, l.platform, l.platform_version, l.mobile, l.model, l.arch, l.bitness, l.city, l.region, l.region_code, l.postal_code, l.metro_code, l.continent, l.latitude, l.longitude, l.timezone, v.title, v.notice_token
          FROM access_key.vw_access v
          LEFT JOIN access_key.access_key l ON (l.type)::text = 'login' AND (l.code)::text = (v.code)::text
         WHERE (v.type)::text = 'ticket' AND (v.code)::text = (NEW.target_code)::text AND (v.step)::text = 'done'
         LIMIT 1;
    ELSE
        INSERT INTO event_log.event_log (type, employee_no, device)
        VALUES ('logout_all', NEW.owner_no, NEW.code);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION access_key.log_event() IS '寫進登入、核准、登出所有裝置時，在 event 庫記一件事（登入的各種結果、device_join、device_add、logout_all），帶上裝置名稱和「不是我」連結的權杖；安全信由 event 庫照偵測規則排。';

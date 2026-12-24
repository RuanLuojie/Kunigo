-- 登出所有裝置是從哪裡按的：每一次登出所有裝置的裝置、位置、IP
CREATE OR REPLACE FUNCTION event_log.logout_place() RETURNS TABLE(device character varying, ua_brands text, platform text, model text, user_agent text, ip_address inet, country text, city text, region text)
    LANGUAGE sql STABLE
    AS $$
    SELECT DISTINCT ON (g.device) g.device, (g.ua_brands)::text, (g.platform)::text, (g.model)::text, (g.user_agent)::text, g.ip_address, (g.country)::text, (g.city)::text, (g.region)::text
      FROM event_log.event_log AS g
     WHERE (g.type)::text = 'logout_all'
     ORDER BY g.device, g.created_at DESC;
$$;

COMMENT ON FUNCTION event_log.logout_place() IS '每一次「登出所有裝置」一列；device 是那一次的編號（access_key 的 code），同一個編號有好幾筆紀錄時取最近的。';

-- 選 IP 清單的紀錄：管理員選了哪一份，在監控台設定的「Cloudflare」記一筆
CREATE OR REPLACE FUNCTION firewall.log_pick() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('service', 'cf', 'Cloudflare', 'update', jsonb_build_array(jsonb_build_object('name', 'IP 清單', 'from', COALESCE((SELECT f.list_name FROM firewall.firewall AS f WHERE f.type = 'pick' AND f.cf_account_id = NEW.cf_account_id AND f.id < NEW.id ORDER BY f.id DESC LIMIT 1), ''), 'to', NEW.list_name)));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION firewall.log_pick() IS '管理員選一份現有的 IP 清單給 Kunigo 用時記一筆紀錄：從哪一份改用哪一份，第一次選的 from 是空的。';

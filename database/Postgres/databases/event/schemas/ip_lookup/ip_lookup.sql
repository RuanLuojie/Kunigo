-- 主題 ip_lookup：IP 資料（拿 IP 去外面查到的事）
CREATE SCHEMA ip_lookup;

COMMENT ON SCHEMA ip_lookup IS 'IP 資料';

GRANT USAGE ON SCHEMA ip_lookup TO kunigo;

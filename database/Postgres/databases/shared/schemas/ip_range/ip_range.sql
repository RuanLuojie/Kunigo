-- 主題 ip_range：哪一段 IP 是哪一國的、哪一段是 Cloudflare 的機器
CREATE SCHEMA ip_range;

COMMENT ON SCHEMA ip_range IS '哪一段 IP 是哪一國的、哪一段是 Cloudflare 的機器';

GRANT USAGE ON SCHEMA ip_range TO kunigo, mailjob, edgejob;

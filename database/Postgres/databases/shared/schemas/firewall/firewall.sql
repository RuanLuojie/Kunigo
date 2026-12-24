-- 防火牆（firewall）：黑名單和偵測規則放上 Cloudflare 的紀錄，和 Kunigo、Cloudflare 兩邊各自有沒有在擋
CREATE SCHEMA firewall;

COMMENT ON SCHEMA firewall IS '防火牆：黑名單和偵測規則放上 Cloudflare 的紀錄，和兩邊各自有沒有在擋';

GRANT USAGE ON SCHEMA firewall TO kunigo, edgejob;

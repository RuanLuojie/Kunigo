-- 連線資訊（connection）：Kunigo 連 Cloudflare 用的連線資訊
CREATE SCHEMA connection;

COMMENT ON SCHEMA connection IS 'Kunigo 連 Cloudflare 用的連線資訊';

GRANT USAGE ON SCHEMA connection TO kunigo, edgejob;

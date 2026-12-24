-- 功能目錄（asset_registry）：左邊功能選單和授權用的每一項功能
CREATE SCHEMA asset_registry;

COMMENT ON SCHEMA asset_registry IS '功能目錄：左邊選單和權限用的每一項功能';

GRANT USAGE ON SCHEMA asset_registry TO kunigo, mailjob, edgejob;

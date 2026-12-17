-- 主題 access_key：登入、裝置、加入碼（本體在 access 庫，這裡只放連過去的外部表）
CREATE SCHEMA access_key;

COMMENT ON SCHEMA access_key IS '登入、裝置、加入碼';

GRANT USAGE ON SCHEMA access_key TO kunigo;

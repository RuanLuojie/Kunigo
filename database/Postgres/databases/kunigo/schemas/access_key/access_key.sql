-- 登入（access_key）：誰能進哪一頁（本體在 shared 庫，這裡只放連過去的外部表）
CREATE SCHEMA access_key;

COMMENT ON SCHEMA access_key IS '登入：誰能進哪一頁';

GRANT USAGE ON SCHEMA access_key TO kunigo;

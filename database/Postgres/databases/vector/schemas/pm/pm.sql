-- 主題 pm：專案管理（本體在別的庫，這裡只放連過去的外部表）
CREATE SCHEMA pm;

COMMENT ON SCHEMA pm IS '專案管理（PM）';

GRANT USAGE ON SCHEMA pm TO kunigo;

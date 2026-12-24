-- 公司資料（brand）：畫面上的時間要用的時區（本體在 shared 庫，這裡只放連過去的外部表）
CREATE SCHEMA brand;

COMMENT ON SCHEMA brand IS '公司資料';

GRANT USAGE ON SCHEMA brand TO kunigo;

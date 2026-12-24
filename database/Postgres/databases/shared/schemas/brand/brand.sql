-- 主題 brand：公司資料，信和畫面上的公司名稱、客服信箱、站台網址都讀這裡
CREATE SCHEMA brand;

COMMENT ON SCHEMA brand IS '公司資料';

GRANT USAGE ON SCHEMA brand TO kunigo, mailjob, edgejob;

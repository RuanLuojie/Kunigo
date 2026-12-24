-- 客戶主題：放公司和聯絡人，讓 PM 管理客戶、開案件
CREATE SCHEMA customer;

COMMENT ON SCHEMA customer IS '客戶';

GRANT USAGE ON SCHEMA customer TO kunigo;

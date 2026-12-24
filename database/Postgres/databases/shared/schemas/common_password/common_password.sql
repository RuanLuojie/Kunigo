-- 主題 common_password：最常見的密碼，設密碼時擋掉一猜就中的
CREATE SCHEMA common_password;

COMMENT ON SCHEMA common_password IS '最常見的密碼，設密碼時擋掉一猜就中的';

GRANT USAGE ON SCHEMA common_password TO kunigo;

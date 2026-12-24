-- 寄信程式的帳號：只寫得進信和寄件服務，照 Row-Level Security 看列；密碼由 init.sql 產生，寫在這支程式的設定檔
CREATE ROLE mailjob LOGIN PASSWORD :'mailjob_password';

COMMENT ON ROLE mailjob IS 'Kunigo 的寄信程式';

-- 資安程式的帳號：只寫得進公司信箱的處理紀錄和收下的信，照 Row-Level Security 看列；密碼由 init.sql 產生，寫在這支程式的設定檔
CREATE ROLE edgejob LOGIN PASSWORD :'edgejob_password';

COMMENT ON ROLE edgejob IS 'Kunigo 的資安程式';

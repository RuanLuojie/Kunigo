-- 站台的帳號：不是最高權限、不擁有任何表，照 Row-Level Security 看列；密碼由 init.sql 產生，寫在這支程式的設定檔
CREATE ROLE kunigo LOGIN PASSWORD :'kunigo_password';

COMMENT ON ROLE kunigo IS 'Kunigo 的站台';

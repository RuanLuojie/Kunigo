-- 每一支程式（站台、MailJob、EdgeJob）連資料庫的帳號；不是最高權限、不擁有任何表，看得到哪幾列照 Row-Level Security
-- 密碼取自 postgres 容器的環境變數 KUNIGO_PASSWORD（deploy/Local/compose.yaml 由 .env 帶入），與連線字串相同
\getenv password KUNIGO_PASSWORD
CREATE ROLE kunigo LOGIN PASSWORD :'password';

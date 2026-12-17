-- 主題 site_key：站台的金鑰（保護表單上的防偽權杖）
CREATE SCHEMA site_key;

COMMENT ON SCHEMA site_key IS '站台的金鑰：保護表單上的防偽權杖，存在資料庫，站台換版、重啟後照樣認得之前發出去的表單';

GRANT USAGE ON SCHEMA site_key TO kunigo;

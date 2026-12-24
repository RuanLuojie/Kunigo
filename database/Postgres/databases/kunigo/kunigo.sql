-- 站台自己的資料：客戶、案件、設計稿、同事之間的通訊、保險箱、向量、站台的金鑰
CREATE DATABASE kunigo TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER icu ICU_LOCALE 'und' LOCALE 'C';

COMMENT ON DATABASE kunigo IS 'Kunigo 的資料庫，還沒建完';

ALTER DATABASE kunigo SET jit = off;

SELECT format('ALTER DATABASE kunigo SET app.service_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

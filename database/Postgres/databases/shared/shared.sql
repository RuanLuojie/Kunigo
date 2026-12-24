-- 共用的資料：人員、登入、功能目錄、寄信、事件和黑名單、公司信箱和 Cloudflare；站台、寄信程式、資安程式都從這裡拿
CREATE DATABASE shared TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER icu ICU_LOCALE 'und' LOCALE 'C';

COMMENT ON DATABASE shared IS 'Kunigo 的資料庫，還沒建完';

ALTER DATABASE shared SET jit = off;

SELECT format('ALTER DATABASE shared SET app.salt_secret = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

SELECT format('ALTER DATABASE shared SET app.mail_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

SELECT format('ALTER DATABASE shared SET app.edge_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

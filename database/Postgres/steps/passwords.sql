-- 每支程式一組新的密碼，連同資料庫在哪裡一起寫進它的設定檔
SELECT replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') AS kunigo_password,
       replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') AS mailjob_password,
       replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') AS edgejob_password,
       CASE WHEN :'HOST' LIKE '/%' THEN 'localhost' ELSE :'HOST' END AS database_host \gset
\set site_settings ',\n  "Site": {\n    "Port": 5080\n  }'
\set database_password :kunigo_password
\o settings/Kunigo/settings.json
\ir settings.sql
\set site_settings ''
\set database_password :mailjob_password
\o settings/Kunigo.MailJob/settings.json
\ir settings.sql
\set database_password :edgejob_password
\o settings/Kunigo.EdgeJob/settings.json
\ir settings.sql
\o

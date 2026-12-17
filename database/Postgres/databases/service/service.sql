-- 服務：客戶、案件和案件的設計稿，和同事之間的通訊
CREATE DATABASE service;

ALTER DATABASE service SET search_path = request, customer;

ALTER DATABASE service CONNECTION LIMIT 30;
ALTER DATABASE service SET jit = off;

-- 加密通訊裡傳的帳密用的鑰匙；建庫時隨機產生，只存在這一庫的設定裡，不放 repo、不放 .env
SELECT format('ALTER DATABASE service SET app.service_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

\connect service

DROP SCHEMA public;

-- edge：公司網域前面那一層（Cloudflare）要換上的設定：權杖、公司信箱轉寄送過的每一筆；黑名單從 event 庫讀；只有 Kunigo.EdgeJob 用
CREATE DATABASE edge;

ALTER DATABASE edge SET search_path = address, connection, principal, access_key, block_list;

-- 加密 Cloudflare 權杖用的鑰匙；建庫時隨機產生，只存在這一庫的設定裡，不放 repo、不放 .env
SELECT format('ALTER DATABASE edge SET app.edge_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

\connect edge

DROP SCHEMA public;

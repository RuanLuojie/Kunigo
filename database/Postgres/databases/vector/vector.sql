-- 向量：其他庫的資料轉成的向量，給相似搜尋用
CREATE DATABASE vector;

ALTER DATABASE vector SET search_path = embedding;

-- 站台自己的連線之外，別的庫每一條讀向量的連線也會連進來（service 讀需求的向量）
ALTER DATABASE vector CONNECTION LIMIT 30;

\connect vector

DROP SCHEMA public;

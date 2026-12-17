-- 主題 embedding：向量（本體在別的庫，這裡只放連過去的外部表）
CREATE SCHEMA embedding;

COMMENT ON SCHEMA embedding IS '向量';

GRANT USAGE ON SCHEMA embedding TO kunigo;

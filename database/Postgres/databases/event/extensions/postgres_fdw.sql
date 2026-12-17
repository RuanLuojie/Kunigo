-- 連到同一台的其他庫讀寫（寄安全信要讀 person、寫 mail）
CREATE EXTENSION IF NOT EXISTS postgres_fdw WITH SCHEMA event_log;

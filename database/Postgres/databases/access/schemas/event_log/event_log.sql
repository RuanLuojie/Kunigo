-- 主題 event_log：每個站台發生過的事（本體在別的庫，這裡只放連過去的外部表）
CREATE SCHEMA event_log;

COMMENT ON SCHEMA event_log IS '每個站台發生過的事';

GRANT USAGE ON SCHEMA event_log TO kunigo;

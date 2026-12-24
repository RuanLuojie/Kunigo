-- 主題 event_log：每個站台發生過的事
CREATE SCHEMA event_log;

COMMENT ON SCHEMA event_log IS '每個站台發生過的事';

GRANT USAGE ON SCHEMA event_log TO kunigo, mailjob, edgejob;

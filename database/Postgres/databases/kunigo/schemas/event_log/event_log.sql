-- event_log 主題：站台自己的庫的紀錄要寫進的事件紀錄（本體在 shared 庫）
CREATE SCHEMA event_log;

COMMENT ON SCHEMA event_log IS '每個站台發生過的事';

GRANT USAGE ON SCHEMA event_log TO kunigo;

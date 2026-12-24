-- 事件紀錄外部表：本體在 shared 庫的 event_log.event_log，欄位照對方的建；站台自己的庫的紀錄寫進同一份
IMPORT FOREIGN SCHEMA event_log LIMIT TO (event_log) FROM SERVER shared INTO event_log;

COMMENT ON FOREIGN TABLE event_log.event_log IS '發生過的事，本體在 shared 庫，這裡只是指標；這一庫的紀錄由 event_log.record 寫。';

GRANT INSERT ON event_log.event_log TO kunigo;

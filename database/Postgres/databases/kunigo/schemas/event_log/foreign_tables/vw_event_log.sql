-- 發生過的事：本體在 shared 庫的 event_log.vw_event_log，欄位照對方的建；客戶、案件、合約範本拿最後修改人員和時間
IMPORT FOREIGN SCHEMA event_log LIMIT TO (vw_event_log) FROM SERVER shared INTO event_log;

GRANT SELECT ON event_log.vw_event_log TO kunigo;

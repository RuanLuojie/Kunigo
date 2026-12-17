-- 監控台要用的寄信紀錄：本體在 mail 庫的 mail.vw_mail_event，欄位照對方的建
IMPORT FOREIGN SCHEMA mail LIMIT TO (vw_mail_event) FROM SERVER mail INTO mail;

GRANT SELECT ON mail.vw_mail_event TO kunigo;

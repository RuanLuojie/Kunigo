-- 啟用中的信件範本；本體在 mail 庫的 message_template.vw_mail_template，欄位照對方的建
IMPORT FOREIGN SCHEMA message_template LIMIT TO (vw_mail_template) FROM SERVER mail INTO message_template;

GRANT SELECT ON message_template.vw_mail_template TO kunigo;

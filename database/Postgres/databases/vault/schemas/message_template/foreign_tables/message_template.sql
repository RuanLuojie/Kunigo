-- 信的範本；本體在 mail 庫的 message_template.message_template，欄位照對方的建
IMPORT FOREIGN SCHEMA message_template LIMIT TO (message_template) FROM SERVER mail INTO message_template;

GRANT SELECT ON message_template.message_template TO kunigo;

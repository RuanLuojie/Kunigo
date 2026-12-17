-- 主題 message_template：信的範本（本體在 mail 庫，這裡只放連過去的外部表）
CREATE SCHEMA message_template;

COMMENT ON SCHEMA message_template IS '信的範本';

GRANT USAGE ON SCHEMA message_template TO kunigo;

-- 主題 mail：要寄的信（本體在 mail 庫，這裡只放連過去的外部表）
CREATE SCHEMA mail;

COMMENT ON SCHEMA mail IS '要寄的信';

GRANT USAGE ON SCHEMA mail TO kunigo;

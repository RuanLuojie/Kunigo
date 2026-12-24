-- 主題 mail：要寄的信
CREATE SCHEMA mail;

COMMENT ON SCHEMA mail IS '要寄的信';

GRANT USAGE ON SCHEMA mail TO kunigo, mailjob, edgejob;

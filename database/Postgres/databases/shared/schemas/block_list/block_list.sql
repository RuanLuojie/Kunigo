-- 黑名單（block_list）：被擋的 IP、網段、國家、信箱、帳號
CREATE SCHEMA block_list;

COMMENT ON SCHEMA block_list IS '黑名單';

GRANT USAGE ON SCHEMA block_list TO kunigo, edgejob, mailjob;

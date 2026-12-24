-- 主題 sender：寄件服務，讓寄信時照管理員排的順序試
CREATE SCHEMA sender;

COMMENT ON SCHEMA sender IS '寄件服務';

GRANT USAGE ON SCHEMA sender TO kunigo, mailjob;

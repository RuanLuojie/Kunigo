-- 主題 sender：寄件服務，一個一列，寄信時照順序試
CREATE SCHEMA sender;

COMMENT ON SCHEMA sender IS '寄件服務';

GRANT USAGE ON SCHEMA sender TO kunigo;

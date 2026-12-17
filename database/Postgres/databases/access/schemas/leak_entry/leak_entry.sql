-- 主題 leak_entry：登入密碼的外洩檢查
CREATE SCHEMA leak_entry;

COMMENT ON SCHEMA leak_entry IS '登入密碼的外洩檢查';

GRANT USAGE ON SCHEMA leak_entry TO kunigo;

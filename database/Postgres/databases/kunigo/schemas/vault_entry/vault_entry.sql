-- 保險箱主題：每一位人員各自的密碼庫發生過的事
CREATE SCHEMA vault_entry;

COMMENT ON SCHEMA vault_entry IS 'One Password 密碼庫發生過的事';

GRANT USAGE ON SCHEMA vault_entry TO kunigo;

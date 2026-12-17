-- One Password：每一位人員各自的密碼庫
CREATE DATABASE vault;

ALTER DATABASE vault SET search_path = vault_entry, principal, mail, message_template;

-- 外洩檢查用的那一對鑰匙（app.breach_private_key、app.breach_key_version）不是建庫時產生；搬正式機時放進這一庫的設定

\connect vault

DROP SCHEMA public;

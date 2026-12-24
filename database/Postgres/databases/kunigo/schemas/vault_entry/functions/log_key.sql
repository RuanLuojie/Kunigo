-- 建好保險箱：寫進鑰匙那一列就記一筆
CREATE OR REPLACE FUNCTION vault_entry.log_key() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM vault_entry.log_vault('vault_new');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION vault_entry.log_key() IS '寫進保險箱的鑰匙（觸發器 vault_entry_log_key）之後，記一筆建立保險箱。';

-- 這張表只增不改；唯一能刪的是移掉一組那一列（remove），刪掉就是復原那一組。其他的列刪了保險箱或帳密就不見了，擋下
CREATE FUNCTION vault_entry.only_undo() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (OLD.type)::text <> 'remove' THEN
        RAISE EXCEPTION '只能復原移掉的帳密' USING CONSTRAINT = 'vault_entry_undo_check';
    END IF;
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION vault_entry.only_undo() IS '刪 vault_entry 的一列之前（觸發器 vault_entry_only_undo）：只有移掉一組那一列（remove）可以刪，刪掉就是復原；其他的擋下（錯誤帶 vault_entry_undo_check 的名稱）。';

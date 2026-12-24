-- 只能復原：保險箱只能刪掉移掉一組那一列，讓那一組回來，其他的擋下
CREATE OR REPLACE FUNCTION vault_entry.only_undo() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM public.refuse(CASE WHEN (OLD.type)::text <> 'remove' THEN '只能復原刪掉的帳密' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION vault_entry.only_undo() IS '刪 vault_entry 的一列之前（觸發器 vault_entry_only_undo）：只有移掉一組那一列（remove）可以刪，刪掉就是復原；其他的擋下。';

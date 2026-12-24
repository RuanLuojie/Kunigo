-- 保險箱的規則：寫進一列之前填好主人和推金鑰的次數，寫不進去的每一個原因一次說完
CREATE OR REPLACE FUNCTION vault_entry.check_entry() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    holder record;
BEGIN
    SELECT v.owner_no, v.iterations INTO holder FROM vault_entry.vw_vault_entry AS v WHERE (v.type)::text = 'account' AND v.account_id = NEW.account_id;

    PERFORM public.refuse(
        CASE WHEN holder.owner_no IS NULL THEN '找不到你的帳號' END,
        CASE WHEN NEW.type = 'key' AND (octet_length(NEW.salt) IS DISTINCT FROM 16 OR octet_length(NEW.iv) IS DISTINCT FROM 16 OR COALESCE(octet_length(NEW.cipher), 0) = 0) THEN '保險箱的內容不完整，重新整理再試一次' END,
        CASE WHEN NEW.type <> 'key' AND NOT EXISTS (SELECT 1 FROM vault_entry.vw_vault_entry AS v WHERE (v.type)::text = 'key') THEN '還沒有保險箱' END,
        CASE WHEN NEW.type IN ('change', 'remove') AND NOT EXISTS (SELECT 1 FROM vault_entry.vw_vault_entry AS v WHERE (v.type)::text = 'item' AND v.id = NEW.item_id) THEN '找不到這一組，可能已經刪了' END,
        CASE WHEN NEW.type IN ('item', 'change') AND (octet_length(NEW.iv) IS DISTINCT FROM 16 OR COALESCE(octet_length(NEW.cipher), 0) = 0) THEN '帳密的內容不完整，重新整理再試一次' END,
        CASE WHEN octet_length(NEW.cipher) > 15000 THEN '帳密的內容太長，存不下' END);

    NEW.owner_no := holder.owner_no;
    IF NEW.type = 'key' THEN
        NEW.iterations := holder.iterations;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION vault_entry.check_entry() IS '寫進 vault_entry 的一列之前（觸發器 vault_entry_check）：主人照登入的那一位填，鑰匙那一列的回合數照 vw_vault_entry 的 account 填；沒有帳號、還沒有保險箱、找不到那一組、內容不完整就擋下，每一個原因用「；」接起來。';

-- 只能復原：合約的紀錄只能收回剛剛的刪除範本，其他的擋下
CREATE OR REPLACE FUNCTION contract.only_undo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('contract_name'));
    PERFORM public.refuse(
        CASE WHEN OLD.type <> 'remove' THEN '只能復原刪除' END,
        CASE WHEN NOT public.can_undo(OLD.created_at) THEN '超過 ' || public.undo_seconds() || ' 秒，無法復原' END,
        (SELECT contract.name_taken(t.id, t.name) || '，要復原先改那一份的名稱' FROM contract.contract t WHERE t.type = 'template' AND t.id = OLD.parent_id));
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION contract.only_undo() IS '刪 contract 的一列之前（觸發器 contract_only_undo）：只有刪除範本那一列可以刪，刪掉就是復原；過了時間（public.can_undo）擋下；刪掉之後已經有同名的範本，也擋下；可用欄位（field）不管。';

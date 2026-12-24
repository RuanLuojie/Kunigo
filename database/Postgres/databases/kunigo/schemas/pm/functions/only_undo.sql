-- 只能復原：案件的紀錄只能收回剛剛的刪除客戶、退回、取消，其他的擋下
CREATE OR REPLACE FUNCTION pm.only_undo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse(
        CASE WHEN OLD.type NOT IN ('remove', 'back', 'cancel', 'resume') THEN '只能復原刪除、退回、取消' END,
        CASE WHEN NOT public.can_undo(OLD.created_at) THEN '超過 ' || public.undo_seconds() || ' 秒，無法復原' END,
        CASE WHEN OLD.type = 'remove' THEN (SELECT customer.name_taken(c.id, c.name) || '，要復原先改那一個的名稱' FROM customer.customer c WHERE c.id = OLD.customer_id) END,
        CASE WHEN OLD.type = 'cancel' THEN pm.open_case(OLD.customer_id, OLD.request_id) END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION pm.only_undo() IS '刪 pm 的一列之前（觸發器 pm_only_undo；案件整張刪掉、階段（stage）不管）：只有刪除客戶、退回、取消那一列可以刪，刪掉就是復原；過了時間（public.can_undo）擋下；客戶刪掉之後已經有同名的、案件取消之後客戶已經有另一張還沒變成訂單的，也擋下。';

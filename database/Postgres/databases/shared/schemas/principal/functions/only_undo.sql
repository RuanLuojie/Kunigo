-- 只能復原：剛刪掉的角色、組織可以拿回來，其他的停用、刪除都不能收回
CREATE OR REPLACE FUNCTION principal.only_undo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    stop record;
    held text := (SELECT (u.type)::text FROM principal.principal AS u WHERE (u.employee_no)::text = OLD.parent_nos[1]);
BEGIN
    SELECT k.name, k.rule ->> 'state' AS state, k.rule -> 'warn' ->> held AS warn INTO stop FROM principal.principal AS k WHERE (k.type)::text = 'stop' AND (k.code)::text = (OLD.type)::text;
    PERFORM public.refuse(
        CASE WHEN stop.warn IS NOT NULL THEN stop.name || CASE WHEN stop.state = 'deleted' THEN '了的' || CASE held WHEN 'user' THEN '人員' WHEN 'role' THEN '角色' ELSE '部門' END || '不能恢復' ELSE '了不能恢復' END
             WHEN NOT public.can_undo(OLD.created_at) THEN '超過 ' || public.undo_seconds() || ' 秒，無法復原' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION principal.only_undo() IS '刪掉停用、刪除那一列之前（觸發器 only_undo）：刪掉它就是復原。那一種停用對這種主體寫了要先確認的字（stop 的 warn，寫著不能恢復）就不能復原，沒寫的在時間內（public.can_undo）可以。';

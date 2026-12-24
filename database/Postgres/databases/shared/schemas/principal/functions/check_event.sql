-- 事件的規則：一位人員、一個角色或組織能不能辦好、發設定連結、更換密碼、停用、刪除
CREATE OR REPLACE FUNCTION principal.check_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held record;
    stop text := (SELECT k.rule ->> 'state' FROM principal.principal AS k WHERE (k.type)::text = 'stop' AND (k.code)::text = (NEW.type)::text);
BEGIN
    NEW.parent_nos := NEW.parent_nos[1:1];
    PERFORM pg_advisory_xact_lock(hashtext('principal.event:' || array_to_string(NEW.parent_nos, '')));
    SELECT v.type, v.name, v.state, COALESCE(v.user_count, 0) AS users, COALESCE(v.role_count, 0) + COALESCE(v.child_count, 0) AS below INTO held
      FROM principal.vw_principal AS v WHERE (v.employee_no)::text = NEW.parent_nos[1];

    PERFORM public.refuse(
        CASE WHEN held.type IS NULL THEN '找不到這一筆，可能已經被刪除' END,
        CASE WHEN held.state = 'deleted' THEN '這一筆已經刪除了' END);
    PERFORM public.refuse(
        CASE WHEN (NEW.type)::text = 'ready' AND held.state IS DISTINCT FROM 'created' THEN '只有狀態是「建立」的人員可以辦好' END,
        CASE WHEN (NEW.type)::text = 'join' AND held.state IS DISTINCT FROM 'ready' THEN '只有狀態是「辦好」的人員可以發設定連結' END,
        CASE WHEN (NEW.type)::text = 'password' AND held.state IS DISTINCT FROM 'ready' THEN '只有狀態是「辦好」的人員可以更換密碼' END,
        CASE WHEN stop = 'suspended' AND held.state = 'suspended' THEN '這一筆已經停用了' END,
        CASE WHEN btrim(NEW.name) <> held.name THEN '名稱打得不一樣' END,
        CASE WHEN stop = 'deleted' AND held.type = 'role' AND held.users > 0 THEN '還有 ' || held.users || ' 位人員是這個角色，先替他們換角色' END,
        CASE WHEN stop = 'deleted' AND held.type = 'organization' AND held.below > 0 THEN '這個部門底下還有 ' || held.below || ' 個角色或子部門，先搬走或刪除' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.check_event() IS '寫進 ready、join、password 和每一種停用（stop 那幾列的 code）之前（觸發器 check_event）：不能做的擋下，錯誤訊息是給使用者看的字；帶了 name 的，要和那一筆的名稱一樣。';

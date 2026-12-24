-- 主體的規則：新增、修改一位人員、一個角色或組織能不能做
CREATE OR REPLACE FUNCTION principal.check_principal() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held principal.principal := OLD;
    self text := COALESCE((held.employee_no)::text, '');
    fresh boolean := TG_OP = 'INSERT';
    parents_fit boolean;
    managers_fit boolean;
BEGIN
    PERFORM public.refuse(
        CASE WHEN NOT fresh AND (held.type IS DISTINCT FROM NEW.type OR EXISTS (SELECT 1 FROM principal.stopped() AS x WHERE x.no = self AND x.state = 'deleted')) THEN '找不到這一筆，可能已經被刪除' END);

    NEW.name := btrim(NEW.name);
    NEW.english_name := CASE WHEN (NEW.type)::text = 'user' THEN NULLIF(btrim(NEW.english_name), '') END;
    NEW.forward_to := CASE WHEN (NEW.type)::text = 'user' THEN NULLIF(btrim(NEW.forward_to), '') END;
    NEW.description := CASE WHEN (NEW.type)::text <> 'user' THEN NULLIF(btrim(NEW.description), '') END;
    NEW.manager_nos := CASE WHEN (NEW.type)::text = 'organization' THEN COALESCE(NEW.manager_nos, '{}') ELSE '{}' END;
    NEW.parent_nos := ARRAY(SELECT n.no FROM unnest(NEW.parent_nos) WITH ORDINALITY AS n(no, seat) WHERE n.no <> '' GROUP BY n.no ORDER BY min(n.seat));

    SELECT bool_and(v.employee_no IS NOT NULL) INTO parents_fit
      FROM unnest(NEW.parent_nos) AS n(no)
      LEFT JOIN principal.vw_principal AS v ON (v.employee_no)::text = n.no AND (v.type)::text = CASE WHEN (NEW.type)::text = 'user' THEN 'role' ELSE 'organization' END AND v.state IS DISTINCT FROM 'deleted';
    SELECT bool_and(v.employee_no IS NOT NULL) INTO managers_fit
      FROM unnest(NEW.manager_nos) AS n(no)
      LEFT JOIN principal.vw_principal AS v ON (v.employee_no)::text = n.no AND (v.type)::text = 'user' AND v.state IS DISTINCT FROM 'deleted';

    PERFORM public.refuse(
        CASE WHEN COALESCE(NEW.name, '') = '' THEN CASE WHEN (NEW.type)::text = 'user' THEN '姓名要 1–100 個字' ELSE '名稱要 1–100 個字' END END,
        CASE WHEN (NEW.type)::text = 'user' AND ((NEW.english_name)::text !~ '^[A-Za-z]+\.[A-Za-z]+$' OR NEW.english_name IS NULL AND (NEW.email IS NULL OR held.english_name IS NOT NULL)) THEN '英文全名要用一個點分成名和姓，只用英文字母（例：Xiaoming.Wang）' END,
        CASE WHEN (NEW.type)::text = 'user' AND ((NEW.forward_to)::text !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' OR NEW.forward_to IS NULL AND (NEW.email IS NULL OR NEW.english_name IS NOT NULL)) THEN '本人信箱的格式不對' END,
        CASE WHEN (fresh OR NEW.parent_nos IS DISTINCT FROM held.parent_nos) AND parents_fit IS NOT TRUE THEN
                  CASE WHEN (NEW.type)::text = 'user' THEN '至少要有一個角色' WHEN (NEW.type)::text = 'role' THEN '要選所屬部門' WHEN NOT parents_fit THEN '找不到上層部門' END END,
        CASE WHEN (NEW.type)::text = 'organization' AND EXISTS (SELECT 1 FROM principal.vw_principal AS v WHERE (v.employee_no)::text = ANY (NEW.parent_nos) AND string_to_array(v.path, '/') @> ARRAY[self]) THEN '「' || NEW.name || '」不能放在自己或自己底下的部門' END,
        CASE WHEN (fresh OR NEW.manager_nos IS DISTINCT FROM held.manager_nos) AND NOT managers_fit THEN '找不到負責人' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.check_principal() IS '新增、修改人員、角色、組織之前（觸發器 check_principal）：不能寫的擋下，錯誤訊息是給使用者看的字；頭尾的空白拿掉，同一個角色只留一次；英文全名、本人信箱只有人員有，說明只有角色和組織有，負責人只有組織有。直接帶公司信箱（email）新增的人員可以沒有英文全名和本人信箱（例：第一次使用建的那一位）。';

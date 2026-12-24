-- 組織紀錄：人員、角色、組織每改一次就在事件紀錄記一筆，畫面上的紀錄照它列
CREATE OR REPLACE FUNCTION principal.log_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    act text := CASE WHEN TG_OP = 'DELETE' THEN 'restore'
                     WHEN (NEW.type)::text NOT IN ('user', 'role', 'organization') THEN CASE WHEN TG_OP = 'INSERT' THEN NEW.type END
                     WHEN TG_OP = 'INSERT' THEN 'create'
                     ELSE 'update' END;
    subject record;
    changes jsonb := '[]'::jsonb;
BEGIN
    SELECT p.type, p.employee_no, p.name INTO subject FROM principal.principal AS p
     WHERE (p.employee_no)::text = CASE WHEN act IN ('create', 'update') THEN (NEW.employee_no)::text WHEN act = 'restore' THEN OLD.parent_nos[1] ELSE NEW.parent_nos[1] END;
    IF act = 'update' THEN
        SELECT COALESCE(jsonb_agg(jsonb_build_object('name', f.label, 'from', v.was, 'to', v.now) ORDER BY f.seat), '[]'::jsonb) INTO changes
          FROM jsonb_each(to_jsonb(NEW)) AS n
          JOIN jsonb_each(to_jsonb(OLD)) AS o ON o.key = n.key AND n.value IS DISTINCT FROM o.value
          JOIN (VALUES ('user', 'name', '姓名', 1), ('user', 'english_name', '英文全名', 2), ('user', 'forward_to', '本人信箱', 3), ('user', 'parent_nos', '角色', 4), ('user', 'asset_codes', '可用功能', 5),
                       ('role', 'name', '名稱', 1), ('role', 'parent_nos', '所屬部門', 2), ('role', 'description', '說明', 3), ('role', 'asset_codes', '可用功能', 4), ('role', 'barred_codes', '不能按的按鈕', 5),
                       ('organization', 'name', '名稱', 1), ('organization', 'parent_nos', '上層部門', 2), ('organization', 'manager_nos', '負責人', 3),
                       ('organization', 'asset_codes', '可用功能', 4), ('organization', 'description', '說明', 5)
               ) AS f(type, key, label, seat) ON f.type = (NEW.type)::text AND replace(f.key, 'barred_codes', 'asset_codes') = n.key
         CROSS JOIN LATERAL (SELECT COALESCE(NULLIF(principal.change_value(f.key, o.value), ''), '—') AS was, COALESCE(NULLIF(principal.change_value(f.key, n.value), ''), '—') AS now) AS v
         WHERE n.key <> 'asset_codes' OR v.was <> v.now;
    END IF;
    IF act IS NOT NULL AND (act <> 'update' OR changes <> '[]'::jsonb) THEN
        PERFORM event_log.log_change(subject.type, subject.employee_no, subject.name, act, changes);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.log_change() IS '人員、角色、組織新增、修改、辦好、發設定連結、更換密碼、停用、刪除、復原時，在事件紀錄記一筆：哪一頁是 user、role、organization，哪一筆是它的 AD；修改的寫畫面上每一個欄位的名稱、從什麼改成什麼，代碼、AD 換成名稱，沒有畫面上的欄位變的不記。';

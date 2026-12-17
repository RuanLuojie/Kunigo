-- 紀錄：人員、角色、組織每被新增、修改、辦好、發設定連結、更換密碼、停用、刪除、復原一次，寫一列 change；不管是站台寫的還是直接在資料庫寫的都記
--   誰做的（actor_no）：從連線的 app.account_id 找出那個人的 AD；直接在資料庫寫的沒有 app.account_id，是空的
--   哪一筆：parent_nos 第一個是那一筆的 AD
--   做了什麼：detail 是 JSON，action 是 create、update、ready、join、password、suspend、delete、restore；
--     update 多帶 changes：改了的每一個欄位的舊值（from）和新值（to），只記人填的欄位（name、english_name、description、parent_nos、manager_nos、forward_to、asset_codes、domain）
--   復原：停用、刪除那一列被拿掉就是復原
CREATE FUNCTION principal.log_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    actor text;
    target text;
    detail jsonb;
BEGIN
    SELECT (a.employee_no)::text INTO actor FROM principal.principal AS a
     WHERE a.id = NULLIF(current_setting('app.account_id', true), '')::int;

    IF TG_OP = 'DELETE' THEN
        target := OLD.parent_nos[1];
        detail := jsonb_build_object('action', 'restore');
    ELSIF (NEW.type)::text IN ('ready', 'join', 'password', 'suspend', 'delete') THEN
        -- 事件列只在寫進來時記一次；之後資料庫自己改它（例：補上信的編號）不算
        IF TG_OP <> 'INSERT' THEN
            RETURN NULL;
        END IF;
        target := NEW.parent_nos[1];
        detail := jsonb_build_object('action', NEW.type);
    ELSIF TG_OP = 'INSERT' THEN
        target := NEW.employee_no;
        detail := jsonb_build_object('action', 'create');
    ELSE
        target := NEW.employee_no;
        SELECT jsonb_build_object('action', 'update', 'changes', jsonb_object_agg(n.key, jsonb_build_object('from', o.value, 'to', n.value)))
          INTO detail
          FROM jsonb_each(to_jsonb(NEW)) AS n
          JOIN jsonb_each(to_jsonb(OLD)) AS o ON o.key = n.key
         WHERE n.key IN ('name', 'english_name', 'description', 'parent_nos', 'manager_nos', 'forward_to', 'asset_codes', 'domain')
           AND n.value IS DISTINCT FROM o.value;
        IF jsonb_typeof(detail -> 'changes') IS DISTINCT FROM 'object' THEN
            RETURN NULL;
        END IF;
    END IF;

    INSERT INTO principal.principal (type, parent_nos, actor_no, detail)
    VALUES ('change', ARRAY[target], actor, detail);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.log_change() IS '人員、角色、組織每被新增、修改、辦好、發設定連結、更換密碼、停用、刪除、復原一次，寫一列 change：誰做的、哪一筆、做了什麼、改了哪些欄位。';

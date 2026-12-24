-- 合約範本的紀錄：管理員新增、改名、換檔、刪除、復原範本，各記一筆
CREATE OR REPLACE FUNCTION contract.log_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    line record;
    target record;
    held text;
BEGIN
    IF TG_OP = 'DELETE' THEN
        line := OLD;
    ELSE
        line := NEW;
    END IF;
    SELECT t.id, t.name INTO target FROM contract.contract AS t WHERE t.id = CASE WHEN line.type = 'template' THEN line.id ELSE line.parent_id END;
    IF line.type = 'remove' THEN
        PERFORM event_log.log_change('contract', (target.id)::text, target.name, CASE WHEN TG_OP = 'DELETE' THEN 'restore' ELSE 'delete' END, '[]'::jsonb);
    ELSIF line.type = 'file' THEN
        SELECT f.name INTO held FROM contract.contract AS f WHERE f.type = 'file' AND f.parent_id = line.parent_id AND f.id < line.id ORDER BY f.id DESC LIMIT 1;
        PERFORM event_log.log_change('contract', (target.id)::text, target.name, CASE WHEN held IS NULL THEN 'create' ELSE 'update' END,
            jsonb_build_array(jsonb_build_object('name', '檔案', 'from', COALESCE(held, ''), 'to', line.name)));
    ELSE
        PERFORM event_log.log_change('contract', (target.id)::text, target.name, 'update',
            jsonb_build_array(jsonb_build_object('name', '名稱', 'from', OLD.name, 'to', NEW.name)));
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION contract.log_contract() IS '登入的人自己動了合約範本時記一筆紀錄：放第一個檔是新增、再放是換檔案、名稱不一樣是改名、刪除、把刪除收回是復原。';

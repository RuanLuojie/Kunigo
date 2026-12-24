-- 目錄管理的紀錄：管理員新增、修改、搬動、移除一個目錄或畫面，各記一筆
CREATE OR REPLACE FUNCTION asset_registry.log_asset() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        PERFORM event_log.log_change('catalog', (OLD.id)::text, OLD.title, 'delete', '[]'::jsonb);
    ELSIF TG_OP = 'INSERT' THEN
        PERFORM event_log.log_change('catalog', (NEW.id)::text, NEW.title, 'create', '[]'::jsonb);
    ELSE
        PERFORM event_log.log_change('catalog', (NEW.id)::text, NEW.title, 'update', jsonb_build_array(
            jsonb_build_object('name', '名稱', 'from', OLD.title, 'to', NEW.title),
            jsonb_build_object('name', '圖示', 'from', COALESCE(OLD.icon, ''), 'to', COALESCE(NEW.icon, '')),
            jsonb_build_object('name', '目錄',
                'from', COALESCE((SELECT g.title FROM asset_registry.asset_registry AS g WHERE (g.code)::text = (OLD.parent_code)::text AND (g.type)::text IN ('module', 'group') LIMIT 1), ''),
                'to', COALESCE((SELECT g.title FROM asset_registry.asset_registry AS g WHERE (g.code)::text = (NEW.parent_code)::text AND (g.type)::text IN ('module', 'group') LIMIT 1), '')),
            jsonb_build_object('name', '順序',
                'from', CASE WHEN OLD.parent_code IS NOT DISTINCT FROM NEW.parent_code THEN '第 ' || (SELECT count(*) + 1 FROM asset_registry.asset_registry AS o
                    WHERE (o.type)::text IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM NEW.parent_code AND o.id <> NEW.id AND o.sort_order <= OLD.sort_order) || ' 個' ELSE '' END,
                'to', CASE WHEN OLD.parent_code IS NOT DISTINCT FROM NEW.parent_code THEN '第 ' || (SELECT count(*) + 1 FROM asset_registry.asset_registry AS o
                    WHERE (o.type)::text IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM NEW.parent_code AND o.id <> NEW.id AND o.sort_order < NEW.sort_order) || ' 個' ELSE '' END),
            jsonb_build_object('name', '網址', 'from', COALESCE(OLD.url, ''), 'to', COALESCE(NEW.url, '')),
            jsonb_build_object('name', '權限 ID', 'from', COALESCE(OLD.code, ''), 'to', COALESCE(NEW.code, '')),
            jsonb_build_object('name', '顯示', 'from', CASE WHEN OLD.is_active THEN '功能樹上看得到' ELSE '隱藏中' END, 'to', CASE WHEN NEW.is_active THEN '功能樹上看得到' ELSE '隱藏中' END)));
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION asset_registry.log_asset() IS '登入的人自己新增、修改、刪除一個目錄或畫面時記一筆紀錄；修改的寫名稱、圖示、目錄、網址、權限 ID、顯示各從什麼改成什麼，只換順序的沒有欄位。';

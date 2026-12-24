-- 目錄跟著改：排到有人的位置後面的往後移；換了代碼，底下的和授權跟著換
CREATE OR REPLACE FUNCTION asset_registry.follow_asset() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.type IN ('module', 'group', 'page') AND EXISTS (SELECT 1 FROM asset_registry.asset_registry AS o
                                                            WHERE o.type IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM NEW.parent_code AND o.id <> NEW.id AND o.sort_order = NEW.sort_order) THEN
        UPDATE asset_registry.asset_registry AS o
           SET sort_order = o.sort_order + 1
         WHERE o.type IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM NEW.parent_code AND o.id <> NEW.id AND o.sort_order >= NEW.sort_order;
    END IF;

    IF TG_OP = 'UPDATE' AND OLD.code IS DISTINCT FROM NEW.code AND OLD.code IS NOT NULL THEN
        UPDATE asset_registry.asset_registry AS o SET parent_code = NEW.code WHERE o.parent_code = OLD.code;
        PERFORM principal.replace_asset_codes(ARRAY[OLD.code::text], ARRAY[NEW.code::text]);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION asset_registry.follow_asset() IS '一列寫好之後（觸發器 asset_registry_follow）：同一層已經有人在那個位置，那個位置起往後移一個；換了代碼，指到它的 parent_code 和拿到它的組織、角色、人員跟著換成新的代碼。';

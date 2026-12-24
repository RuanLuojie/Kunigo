-- 移除一項：底下每一層一起刪，授權跟著拿掉；目錄管理、角色和它們的上一層不能移除
CREATE OR REPLACE FUNCTION asset_registry.remove_branch() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    self record;
BEGIN
    SELECT v.is_guarded, v.branch_ids, v.branch_codes::text[] AS codes INTO self FROM asset_registry.vw_asset_registry AS v WHERE v.type = 'catalog' AND v.asset_id = OLD.id AND v.page_id IS NULL;
    PERFORM public.refuse(CASE WHEN self.is_guarded THEN '目錄管理和角色要一直進得來，它們和它們的上一層不能隱藏、移除、搬到別的目錄，網址也不能改' END);

    DELETE FROM asset_registry.asset_registry AS o WHERE o.id = ANY (self.branch_ids) AND o.id <> OLD.id;
    PERFORM principal.replace_asset_codes(self.codes, array_fill(NULL::text, ARRAY[cardinality(self.codes)])) WHERE cardinality(self.codes) > 0;
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION asset_registry.remove_branch() IS '刪掉一個目錄或畫面之前（觸發器 asset_registry_remove）：目錄管理、角色和它們的上一層擋下；底下每一層一起刪，拿到它們的組織、角色、人員跟著拿掉。';

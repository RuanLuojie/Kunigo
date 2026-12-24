-- 拖曳放下：管理員把畫面放進目錄，或把一項放到另一項的位置
CREATE OR REPLACE FUNCTION asset_registry.drop_asset(p_id integer, target integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    place record;
BEGIN
    SELECT o.type, o.code, o.parent_code, o.sort_order INTO place FROM asset_registry.asset_registry AS o WHERE o.id = target AND (o.type)::text <> 'component' FOR UPDATE;
    UPDATE asset_registry.asset_registry AS a
       SET parent_code = CASE WHEN (a.type)::text = 'page' AND (place.type)::text <> 'page' THEN place.code ELSE place.parent_code END,
           sort_order = CASE WHEN (a.type)::text = 'page' AND (place.type)::text <> 'page' THEN NULL ELSE place.sort_order END
     WHERE a.id = p_id AND (a.type)::text <> 'component';
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這一筆已經不存在，重新整理後再看' END);
END;
$$;

COMMENT ON FUNCTION asset_registry.drop_asset(integer, integer) IS '把編號是 p_id 的一項放到 target 那一項上：畫面放到目錄上排到那個目錄的最後，其他放到 target 目前位置，原本在那裡的往後移。放不進去的由觸發器 asset_registry_check 擋下。站台直接叫。';

GRANT EXECUTE ON FUNCTION asset_registry.drop_asset(integer, integer) TO kunigo;

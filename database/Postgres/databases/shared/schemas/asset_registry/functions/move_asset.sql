-- 上移、下移：管理員把功能選單的一項在同一層移一個
CREATE OR REPLACE FUNCTION asset_registry.move_asset(p_id integer, step integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM 1 FROM asset_registry.asset_registry AS o
      WHERE (o.type)::text IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM (SELECT a.parent_code FROM asset_registry.asset_registry AS a WHERE a.id = p_id)
      ORDER BY o.id FOR UPDATE;
    UPDATE asset_registry.asset_registry AS a
       SET sort_order = CASE WHEN step < 0 THEN v.up_order ELSE v.down_order END
      FROM asset_registry.vw_asset_registry AS v
     WHERE a.id = p_id AND (v.type)::text = 'catalog' AND v.asset_id = a.id AND v.page_id IS NULL;
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這一筆已經不存在，重新整理後再看' END);
END;
$$;

COMMENT ON FUNCTION asset_registry.move_asset(integer, integer) IS '把編號是 p_id 的目錄或畫面在同一層移一個：step 小於 0 往前，其他往後，已經在最前、最後的不動。照按下去那時的順序算，兩個人同時移，後面那個接在前面那個的結果上。站台直接叫。';

GRANT EXECUTE ON FUNCTION asset_registry.move_asset(integer, integer) TO kunigo;

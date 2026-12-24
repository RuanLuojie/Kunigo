-- 移除一項：管理員打出名稱才移除，不會按錯
CREATE OR REPLACE FUNCTION asset_registry.remove_asset(p_id integer, said text) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    held text := (SELECT a.title FROM asset_registry.asset_registry AS a WHERE a.id = p_id AND (a.type)::text <> 'component');
BEGIN
    PERFORM public.refuse(CASE WHEN held IS NULL THEN '這一筆已經不存在，重新整理後再看' WHEN held IS DISTINCT FROM btrim(said) THEN '打出的名稱不對' END);
    DELETE FROM asset_registry.asset_registry AS a WHERE a.id = p_id;
    RETURN held;
END;
$$;

COMMENT ON FUNCTION asset_registry.remove_asset(integer, text) IS '移除編號是 p_id 的目錄或畫面，回它的名稱；said 是使用者打出的名稱，不一樣就擋下。底下的每一層和授權由觸發器 asset_registry_remove 一起拿掉。站台直接叫。';

GRANT EXECUTE ON FUNCTION asset_registry.remove_asset(integer, text) TO kunigo;

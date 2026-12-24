-- 範本同名：新增、改名、復原一份範本時，看還在的範本有沒有一樣的名稱
CREATE OR REPLACE FUNCTION contract.name_taken(id bigint, name text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT '已經有一份叫「' || name_taken.name || '」的範本'
     WHERE EXISTS (SELECT 1 FROM contract.vw_contract AS t WHERE t.type = 'template' AND t.name = name_taken.name AND t.id <> name_taken.id);
$$;

COMMENT ON FUNCTION contract.name_taken(bigint, text) IS '名稱跟別的還在的範本一樣時回原因，沒有一樣的回空的：id 是這一份範本自己，name 是它的名稱；新增、改名（check_contract）和復原（only_undo）都問它。';

GRANT EXECUTE ON FUNCTION contract.name_taken(bigint, text) TO kunigo;

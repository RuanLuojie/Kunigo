-- 客戶同名：新增、修改、復原一個客戶時，看還在的客戶有沒有一樣的名稱
CREATE OR REPLACE FUNCTION customer.name_taken(id integer, name text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT '已經有「' || name_taken.name || '」這個客戶'
     WHERE EXISTS (SELECT 1 FROM pm.vw_pm AS c WHERE c.type = 'customer' AND c.name = name_taken.name AND c.id <> name_taken.id::text);
$$;

COMMENT ON FUNCTION customer.name_taken(integer, text) IS '名稱跟別的還在的客戶一樣時回原因，沒有一樣的回空的：id 是這一個客戶自己（customer 的 company 那一列），name 是它的名稱；新增、修改（check_customer）和復原（pm.only_undo）都問它。';

GRANT EXECUTE ON FUNCTION customer.name_taken(integer, text) TO kunigo;

-- 網址的網域：從一個網址拿出網域，不含埠
CREATE OR REPLACE FUNCTION brand.host_of(url text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT lower(substring($1 FROM '^[a-zA-Z]+://(\[[^\]]+\]|[^/:?#\s]+)'));
$$;

COMMENT ON FUNCTION brand.host_of(text) IS '一個網址（http:// 或 https:// 開頭）的網域，小寫，不含埠；不是網址是空的。';

GRANT EXECUTE ON FUNCTION brand.host_of(text) TO kunigo, edgejob;

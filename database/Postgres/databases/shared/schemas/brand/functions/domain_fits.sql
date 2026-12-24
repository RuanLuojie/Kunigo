-- 公司網域的格式：開始使用和服務設定填的公司網域對不對
CREATE OR REPLACE FUNCTION brand.domain_fits(domain text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE($1, '') ~* '^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$';
$$;

COMMENT ON FUNCTION brand.domain_fits(text) IS '公司網域的格式對不對（例：example.com）；沒填是不對。';

GRANT EXECUTE ON FUNCTION brand.domain_fits(text) TO kunigo;

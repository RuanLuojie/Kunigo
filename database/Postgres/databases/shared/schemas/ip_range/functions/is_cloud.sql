-- 雲端機房：一家網路在不在雲端機房的清單上
CREATE OR REPLACE FUNCTION ip_range.is_cloud(asn text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM ip_range.ip_range AS r WHERE (r.type)::text = 'cloud' AND r.asn = (is_cloud.asn)::bigint);
$$;

COMMENT ON FUNCTION ip_range.is_cloud(text) IS '這個網路編號在雲端機房的清單上；空的不算。';

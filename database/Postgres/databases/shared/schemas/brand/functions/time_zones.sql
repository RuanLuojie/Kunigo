-- 能選的時區：讓管理員在公司資料選時區，不用自己打
CREATE OR REPLACE FUNCTION brand.time_zones() RETURNS TABLE(name text, offset_text text)
    LANGUAGE sql STABLE
    AS $$
    SELECT z.name, 'UTC' || CASE WHEN z.utc_offset < interval '0' THEN '-' || to_char(-z.utc_offset, 'HH24:MI') ELSE '+' || to_char(z.utc_offset, 'HH24:MI') END
      FROM pg_timezone_names AS z
     WHERE z.name ~ '^(Africa|America|Antarctica|Arctic|Asia|Atlantic|Australia|Europe|Indian|Pacific)/' ORDER BY z.name;
$$;

COMMENT ON FUNCTION brand.time_zones() IS '公司資料能選的每一個時區：地區/城市的名稱，和現在跟世界標準時間差多久。';

GRANT EXECUTE ON FUNCTION brand.time_zones() TO kunigo;

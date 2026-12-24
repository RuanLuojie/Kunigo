-- 站台的門：訪客打的這個網域打不打得開站台、用的是 http 還是 https
CREATE OR REPLACE FUNCTION brand.door(host text) RETURNS TABLE(opens boolean, scheme text, site text)
    LANGUAGE sql STABLE
    AS $$
    SELECT b.site IS NULL OR lower(door.host) = 'localhost' OR lower(door.host) = brand.host_of(b.site),
           CASE WHEN lower(door.host) = brand.host_of(b.site) AND b.site ILIKE 'https://%' THEN 'https' ELSE 'http' END,
           CASE WHEN lower(door.host) <> 'localhost' THEN (b.site)::text END
      FROM (SELECT 1) AS one
      LEFT JOIN brand.vw_brand AS b ON true;
$$;

COMMENT ON FUNCTION brand.door(text) IS '訪客打的網域（不含埠）：opens 是打不打得開站台（公司資料的站台網址就是它、這台電腦的 localhost，或站台網址還沒填）；scheme 是這個網域用的 http 或 https；site 是站台網址，用 localhost 打開、還沒填的是空的。';

GRANT EXECUTE ON FUNCTION brand.door(text) TO kunigo;

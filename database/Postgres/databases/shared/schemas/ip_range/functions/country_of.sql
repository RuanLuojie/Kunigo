-- 國家：一個 IP 是哪一國的，接不接 Cloudflare 都照同一份資料
CREATE OR REPLACE FUNCTION ip_range.country_of(ip inet) RETURNS character(2)
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE WHEN r.last_ip >= country_of.ip THEN r.country END
      FROM ip_range.ip_range AS r
     WHERE (r.type)::text = 'country' AND r.first_ip <= country_of.ip
     ORDER BY r.first_ip DESC
     LIMIT 1;
$$;

COMMENT ON FUNCTION ip_range.country_of(inet) IS '一個 IP 的國家（ISO 兩碼）；資料裡沒有的（例：內網）是空的。';

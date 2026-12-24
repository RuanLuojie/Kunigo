-- 哪一家網路：一個 IP 是哪一家電信、機房的，接不接 Cloudflare 都照同一份資料
CREATE OR REPLACE FUNCTION ip_range.asn_of(ip inet) RETURNS bigint
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE WHEN r.last_ip >= asn_of.ip THEN r.asn END
      FROM ip_range.ip_range AS r
     WHERE (r.type)::text = 'network' AND r.first_ip <= asn_of.ip
     ORDER BY r.first_ip DESC
     LIMIT 1;
$$;

COMMENT ON FUNCTION ip_range.asn_of(inet) IS '一個 IP 的網路編號（AS 編號）；資料裡沒有的（例：內網）是空的。';

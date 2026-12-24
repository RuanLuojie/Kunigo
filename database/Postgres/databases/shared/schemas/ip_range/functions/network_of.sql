-- 網段：同一個人的裝置換位址時，看得出還是不是同一個地方
CREATE OR REPLACE FUNCTION ip_range.network_of(ip inet) RETURNS cidr
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT network(set_masklen(ip, CASE family(ip) WHEN 6 THEN 64 ELSE 32 END));
$$;

COMMENT ON FUNCTION ip_range.network_of(inet) IS '一個 IP 的網段：IPv6 取前 64 位，IPv4 是整個位址。';

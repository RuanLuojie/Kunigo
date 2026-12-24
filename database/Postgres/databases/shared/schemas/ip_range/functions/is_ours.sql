-- 自己人：這台電腦、這台電腦上的容器、Cloudflare 的機器，都不是訪客
CREATE OR REPLACE FUNCTION ip_range.is_ours(ip inet) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM ip_range.ip_range AS r WHERE (r.type)::text IN ('local', 'cloudflare') AND is_ours.ip BETWEEN r.first_ip AND r.last_ip);
$$;

COMMENT ON FUNCTION ip_range.is_ours(inet) IS '一個 IP 是不是自己人：站台自己那一台（local，站台啟動時寫，跑在容器裡的連同它自己的網段）、Cloudflare 的機器；自己人不是訪客，也不會被擋。';

GRANT EXECUTE ON FUNCTION ip_range.is_ours(inet) TO kunigo;

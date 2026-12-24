-- 站台自己那一台的位址：站台啟動時整批換成現在的
CREATE OR REPLACE FUNCTION ip_range.set_local(ranges cidr[]) RETURNS void
    LANGUAGE sql
    AS $$
    DELETE FROM ip_range.ip_range WHERE (type)::text = 'local';
    INSERT INTO ip_range.ip_range (type, first_ip, last_ip, source)
    SELECT DISTINCT 'local', (host(network(r.range)))::inet, (host(broadcast(r.range)))::inet, 'local' FROM unnest(ranges) AS r(range);
$$;

COMMENT ON FUNCTION ip_range.set_local(cidr[]) IS '站台啟動時說哪些位址是自己那一台的：這台電腦自己，跑在容器裡的再加上它自己接著的每一段網路；換了網段，下次啟動就是新的。';

GRANT EXECUTE ON FUNCTION ip_range.set_local(cidr[]) TO kunigo;

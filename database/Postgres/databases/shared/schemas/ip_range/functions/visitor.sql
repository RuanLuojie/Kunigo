-- 訪客：從最靠近站台的那一站往外看，第一個不是自己人的位址；再往外的是訪客自己寫的，不算數
CREATE OR REPLACE FUNCTION ip_range.visitor(chain inet[], mark text) RETURNS TABLE(ip inet, country character(2), by_cloudflare boolean)
    LANGUAGE sql STABLE
    AS $$
    SELECT v.ip, ip_range.country_of(v.ip), EXISTS (SELECT 1 FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare' AND c.mark = visitor.mark)
      FROM (SELECT COALESCE((SELECT h.ip FROM unnest(chain) WITH ORDINALITY AS h(ip, place) WHERE NOT ip_range.is_ours(h.ip) ORDER BY h.place DESC LIMIT 1), '127.0.0.1') AS ip) AS v;
$$;

COMMENT ON FUNCTION ip_range.visitor(inet[], text) IS '一個請求的訪客：chain 是一路上每一站寫下的位址（X-Forwarded-For），最靠近站台的在最後；都是自己人就是在這台電腦上開的，ip 是 127.0.0.1。mark 是請求帶來的那一組字，跟 Kunigo 放在 Cloudflare 上的一樣時 by_cloudflare 是 true，Cloudflare 帶來的線索才算數。';

GRANT EXECUTE ON FUNCTION ip_range.visitor(inet[], text) TO kunigo;

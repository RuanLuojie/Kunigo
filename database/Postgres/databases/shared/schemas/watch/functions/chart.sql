-- 長條圖：把時間點切成從現在往回數的小格，算出每一格多少、這一段和前一段各多少
CREATE OR REPLACE FUNCTION watch.chart(p_at timestamp with time zone[], p_amount numeric[], p_slots integer, p_step interval, p_mean boolean) RETURNS TABLE(now numeric, before numeric, lines text[], bars text[], heights numeric[], whens text[], axis text[])
    LANGUAGE sql
    STABLE
    AS $$
WITH spot AS (
    SELECT GREATEST(0, floor(extract(epoch FROM now() - s.at) / extract(epoch FROM p_step)))::integer AS slot, s.amount
      FROM unnest(p_at, p_amount) AS s(at, amount)
), hit AS (
    SELECT slot, CASE WHEN p_mean THEN round(avg(amount)) ELSE sum(amount) END AS total FROM spot WHERE slot < p_slots GROUP BY slot
), bar AS (
    SELECT n.no, COALESCE(h.total, 0) AS total, now() - p_step * (n.no + 1) AS since, now() - p_step * n.no AS until
      FROM generate_series(0, p_slots - 1) AS n(no)
      LEFT JOIN hit AS h ON h.slot = n.no
), peak AS (
    SELECT min(k.step * power(10, floor(log(m.high)))) AS top
      FROM (SELECT GREATEST(2, max(total)) AS high FROM bar) AS m
     CROSS JOIN (VALUES (1), (2), (5), (10)) AS k(step)
     WHERE k.step * power(10, floor(log(m.high))) >= m.high
), part AS (
    SELECT CASE WHEN p_mean THEN round(avg(amount) FILTER (WHERE slot < p_slots)) ELSE COALESCE(sum(amount) FILTER (WHERE slot < p_slots), 0) END AS now,
           CASE WHEN p_mean THEN round(avg(amount) FILTER (WHERE slot BETWEEN p_slots AND p_slots * 2 - 1)) ELSE COALESCE(sum(amount) FILTER (WHERE slot BETWEEN p_slots AND p_slots * 2 - 1), 0) END AS before
      FROM spot
), clock AS (
    SELECT CASE WHEN p_step < interval '1 day' THEN 'HH24:MI' ELSE 'MM-DD' END AS short,
           CASE WHEN p_step < interval '1 day' THEN 'HH24:MI' ELSE 'MM-DD HH24:MI' END AS long
)
SELECT (SELECT s.now FROM part AS s),
       (SELECT s.before FROM part AS s),
       (SELECT array_agg(rtrim(to_char(p.top * s.share, 'FM999,999,990.9'), '.') ORDER BY s.share DESC) FROM peak AS p CROSS JOIN (VALUES (1), (0.5), (0)) AS s(share)),
       (SELECT array_agg(to_char(b.total, 'FM999,999,990') ORDER BY b.no DESC) FROM bar AS b),
       (SELECT array_agg(round(b.total / p.top * 100, 2) ORDER BY b.no DESC) FROM bar AS b CROSS JOIN peak AS p),
       (SELECT array_agg(to_char(b.since AT TIME ZONE (SELECT brand.time_zone()), 'MM-DD HH24:MI') || ' 到 ' || to_char(b.until AT TIME ZONE (SELECT brand.time_zone()), c.long) ORDER BY b.no DESC) FROM bar AS b CROSS JOIN clock AS c),
       (SELECT ARRAY[to_char((now() - p_step * p_slots) AT TIME ZONE (SELECT brand.time_zone()), c.short),
                     to_char((now() - p_step * p_slots / 2) AT TIME ZONE (SELECT brand.time_zone()), c.short),
                     '現在'] FROM clock AS c)
$$;

COMMENT ON FUNCTION watch.chart(timestamp with time zone[], numeric[], integer, interval, boolean) IS '監控台的長條圖：時間點切成從現在往回數的小格，回一列：now 這一段、before 前一段各多少，lines 三條橫線的字（由上往下），bars 每一根的數字、heights 每一根佔整張圖高的百分比、whens 每一根從什麼時候到什麼時候（三欄同一個位置是同一根，舊的在前），axis 橫軸最左、中間、最右的字。';

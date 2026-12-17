-- 長條圖：把一個一個時間點，切成從現在往回數的 p_slots 小格（一格 p_step），算出每一小格多少、這一段和前一段各多少
-- p_mean：true 是平均（例：平均等待），false 是加總；平均的一個都沒有時，now、before 是空的
-- 回 {now, before, lines: [三條橫線的字，上到下], bars: [{text, height 佔整張圖高的百分比, when}，舊的在前], axis: [最左、中間、最右的時間]}
CREATE FUNCTION event_log.chart(p_at timestamp with time zone[], p_amount numeric[], p_slots integer, p_step interval, p_mean boolean) RETURNS jsonb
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
    -- 最上面那條線：比最高的那一根大的第一個 1、2、5、10 的倍數，最小是 2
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
SELECT jsonb_build_object(
           'now', (SELECT now FROM part),
           'before', (SELECT before FROM part),
           'lines', (SELECT jsonb_agg(rtrim(to_char(p.top * s.share, 'FM999,999,990.9'), '.') ORDER BY s.share DESC) FROM peak AS p CROSS JOIN (VALUES (1), (0.5), (0)) AS s(share)),
           'bars', (SELECT jsonb_agg(jsonb_build_object(
                               'text', to_char(b.total, 'FM999,999,990'),
                               'height', round(b.total / p.top * 100, 2),
                               'when', to_char(b.since AT TIME ZONE 'Asia/Taipei', 'MM-DD HH24:MI') || ' 到 ' || to_char(b.until AT TIME ZONE 'Asia/Taipei', c.long))
                           ORDER BY b.no DESC)
                      FROM bar AS b CROSS JOIN peak AS p CROSS JOIN clock AS c),
           'axis', (SELECT jsonb_build_array(
                               to_char((now() - p_step * p_slots) AT TIME ZONE 'Asia/Taipei', c.short),
                               to_char((now() - p_step * p_slots / 2) AT TIME ZONE 'Asia/Taipei', c.short),
                               '現在') FROM clock AS c))
$$;

COMMENT ON FUNCTION event_log.chart(timestamp with time zone[], numeric[], integer, interval, boolean) IS '監控台的長條圖：時間點切成從現在往回數的小格，回這一段、前一段各多少，三條橫線、每一根、橫軸要寫的字。';

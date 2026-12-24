-- 顏色的亮度：一個顏色看起來多亮，挑看得清楚的字色時用
CREATE OR REPLACE FUNCTION public.brightness(color text) RETURNS numeric
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT sum(w.weight * CASE WHEN c.value <= 0.04045 THEN c.value / 12.92 ELSE power((c.value + 0.055) / 1.055, 2.4) END)
      FROM (VALUES (0, 0.2126), (1, 0.7152), (2, 0.0722)) AS w(seat, weight)
     CROSS JOIN LATERAL (SELECT get_byte(decode(substr(color, 2), 'hex'), w.seat) / 255.0 AS value) AS c;
$$;

COMMENT ON FUNCTION public.brightness(text) IS '顏色（# 加 6 碼）的相對亮度，0（黑）到 1（白），照 WCAG 的算法。';

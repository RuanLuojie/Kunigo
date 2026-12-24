-- 顏色的三個數字：樣式裡要自己加透明度時用
CREATE OR REPLACE FUNCTION public.rgb(color text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT string_agg((get_byte(decode(substr(color, 2), 'hex'), s))::text, ', ' ORDER BY s) FROM generate_series(0, 2) AS s;
$$;

COMMENT ON FUNCTION public.rgb(text) IS '把顏色（# 加 6 碼）寫成紅、綠、藍三個 0 到 255 的數字，例 #2c5fa8 是 44, 95, 168。';

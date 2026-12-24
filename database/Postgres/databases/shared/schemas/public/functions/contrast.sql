-- 對比：兩個顏色疊在一起看不看得清楚
CREATE OR REPLACE FUNCTION public.contrast(one text, other text) RETURNS numeric
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT (greatest(public.brightness(one), public.brightness(other)) + 0.05) / (least(public.brightness(one), public.brightness(other)) + 0.05);
$$;

COMMENT ON FUNCTION public.contrast(text, text) IS '兩個顏色（# 加 6 碼）的對比，1（一樣）到 21（黑和白），照 WCAG 的算法；字要 4.5 以上才看得清楚。';

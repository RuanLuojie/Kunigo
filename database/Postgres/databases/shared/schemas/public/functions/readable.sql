-- 看得清楚的顏色：一個顏色拿來當字太淺、太深時，往看得清楚的那一邊調到剛好
CREATE OR REPLACE FUNCTION public.readable(color text, ground text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
    ink text := public.ink_on(ground);
    shade text;
BEGIN
    FOR step IN 0..20 LOOP
        shade := public.mix(color, ink, step / 20.0);
        EXIT WHEN public.contrast(shade, ground) >= 4.5;
    END LOOP;
    RETURN shade;
END;
$$;

COMMENT ON FUNCTION public.readable(text, text) IS '把 color 往 ground 上看得清楚的字色調，調到對比 4.5 就停；本來就看得清楚的不動。';

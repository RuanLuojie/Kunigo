-- 底上的字色：深色和淺色挑看得清楚的那一個
CREATE OR REPLACE FUNCTION public.ink_on(ground text, light text DEFAULT '#fbfbfa', dark text DEFAULT '#1b1b1a') RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT CASE WHEN public.contrast(light, ground) >= public.contrast(dark, ground) THEN light ELSE dark END;
$$;

COMMENT ON FUNCTION public.ink_on(text, text, text) IS '字要疊在 ground 這個底色上時，淺色 light 和深色 dark 哪一個對比高就用哪一個。';

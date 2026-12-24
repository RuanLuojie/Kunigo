-- 地點：讓我的裝置和安全信用同一種寫法寫出從哪裡來
CREATE OR REPLACE FUNCTION ip_range.place_name(city text, region text, country text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE(NULLIF(concat_ws(', ', city, region, country), ''), '—');
$$;

COMMENT ON FUNCTION ip_range.place_name(text, text, text) IS '城市、區域、國家接成一行；都沒有是「—」。';

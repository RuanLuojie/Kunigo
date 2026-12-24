-- 圖的網址：畫面照它拿圖
CREATE OR REPLACE FUNCTION site_style.url(code text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE((i.path)::text, '/style/' || i.code) FROM site_style.site_style AS i WHERE i.type = 'image' AND i.code = url.code;
$$;

COMMENT ON FUNCTION site_style.url(text) IS '一張圖在站台上的網址；沒有這張圖是空的。';

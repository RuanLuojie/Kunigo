-- 瀏覽器分頁的圖示：瀏覽器是淺色、深色時各墊看得清楚的底
CREATE OR REPLACE FUNCTION site_style.make_tab() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO site_style.site_style (type, code, content_type, width, height, saver_no, content)
    VALUES ('image', regexp_replace(NEW.code, '-96$', '-tab'), 'image/svg+xml', NEW.width, NEW.height, NEW.saver_no,
            convert_to(format('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96"><style>rect{fill:%s}@media (prefers-color-scheme:dark){rect{fill:%s}}</style><rect width="96" height="96" rx="18"/><image width="96" height="96" href="data:image/png;base64,%s"/></svg>',
                              COALESCE(NEW.plate_light, 'none'), COALESCE(NEW.plate_dark, 'none'), translate(encode(NEW.content, 'base64'), E'\n', '')), 'UTF8'));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION site_style.make_tab() IS '標誌的 96 像素圖示寫進來之後，做出瀏覽器分頁用的那一張（<code>-tab）：分頁列是淺色、深色時各墊 plate_light、plate_dark 的底，不用墊的是透明的。';

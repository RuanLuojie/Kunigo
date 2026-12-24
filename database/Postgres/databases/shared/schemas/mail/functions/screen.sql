-- 信的 html 放在畫面上看之前：拿掉會跑的東西和會換掉整頁的標籤，只留看得到的內容和樣式
CREATE OR REPLACE FUNCTION mail.screen(html text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
    s text := html;
    tag text;
    was text;
BEGIN
    FOREACH tag IN ARRAY ARRAY['script', 'iframe', 'object', 'embed', 'frameset', 'frame', 'applet', 'noscript'] LOOP
        s := regexp_replace(s, '<' || tag || '\y[^>]*?>.*?</' || tag || '\s*?>', '', 'gi');
    END LOOP;
    s := regexp_replace(s, '<(script|iframe|object|embed|frameset|frame|applet|noscript|meta|base)\y[^>]*>', '', 'gi');

    LOOP
        was := s;
        s := regexp_replace(s, '(<[^>]*)\s+on[a-z]+\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)', '\1', 'gi');
        EXIT WHEN s = was;
    END LOOP;

    RETURN regexp_replace(s, '(=\s*["'']?\s*)javascript\s*:', '\1about:blank#', 'gi');
END;
$$;

COMMENT ON FUNCTION mail.screen(text) IS '信的 html 放在畫面上看之前：拿掉 script、iframe、object、embed、frame、applet、noscript、meta、base 和 on 開頭的屬性，javascript: 網址換成 about:blank。';

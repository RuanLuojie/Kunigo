-- 信的 html 放在畫面上看之前：拿掉會跑的東西和會換掉整頁的標籤，只留看得到的內容和樣式
--   畫面上是放在不跑程式的框（iframe sandbox）裡看，這裡再拿掉一次：script、iframe、object、embed、frameset、frame、applet、noscript 整段，
--   還有沒收尾的這些標籤和 meta、base 標籤，on 開頭的屬性（onclick、onload…），屬性值裡的 javascript: 網址換成 about:blank
CREATE FUNCTION mail.screen(html text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
    s text := html;
    tag text;
    was text;
BEGIN
    -- 一種標籤一次、不分組：Postgres 的規則式有括號分組時整段變成取最長，會從第一個 <script> 拿到最後一個 </script>
    FOREACH tag IN ARRAY ARRAY['script', 'iframe', 'object', 'embed', 'frameset', 'frame', 'applet', 'noscript'] LOOP
        s := regexp_replace(s, '<' || tag || '\y[^>]*?>.*?</' || tag || '\s*?>', '', 'gi');
    END LOOP;
    s := regexp_replace(s, '<(script|iframe|object|embed|frameset|frame|applet|noscript|meta|base)\y[^>]*>', '', 'gi');

    -- on 開頭的屬性：一次拿掉一個標籤裡的一個，拿到沒有為止
    LOOP
        was := s;
        s := regexp_replace(s, '(<[^>]*)\s+on[a-z]+\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)', '\1', 'gi');
        EXIT WHEN s = was;
    END LOOP;

    RETURN regexp_replace(s, '(=\s*["'']?\s*)javascript\s*:', '\1about:blank#', 'gi');
END;
$$;

COMMENT ON FUNCTION mail.screen(text) IS '信的 html 放在畫面上看之前：拿掉 script、iframe、object、embed、frame、applet、noscript、meta、base 和 on 開頭的屬性，javascript: 網址換成 about:blank。';

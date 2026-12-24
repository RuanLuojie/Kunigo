-- 純文字放進 html：&、<、>、" 跳脫，換行換成 <br>；只有純文字的信、草稿、簽名要放進 html 時用
CREATE OR REPLACE FUNCTION mail.text_html(text text) RETURNS text
    LANGUAGE sql IMMUTABLE STRICT
    AS $$
SELECT regexp_replace(replace(replace(replace(replace(text, '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;'), '\r?\n', '<br>', 'g');
$$;

COMMENT ON FUNCTION mail.text_html(text) IS '純文字放進 html：&、<、>、" 跳脫，換行換成 <br>。';

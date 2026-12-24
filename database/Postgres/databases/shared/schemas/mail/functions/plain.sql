-- html 的純文字版：清單上內文的開頭、搜尋、規則比對內文、簽名算字數都用它
CREATE OR REPLACE FUNCTION mail.plain(html text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
    s text := html;
    mark constant text := chr(1);
    tag text;
    one record;
BEGIN
    s := regexp_replace(s, '<!--.*?-->', '', 'g');
    FOREACH tag IN ARRAY ARRAY['head', 'style', 'script', 'title'] LOOP
        s := regexp_replace(s, '<' || tag || '\y[^>]*?>.*?</' || tag || '\s*?>', '', 'gi');
    END LOOP;
    s := regexp_replace(s, '\s+', ' ', 'g');
    s := regexp_replace(s, '<br\s*/?>\s*(?=</(div|p|li|h[1-6]|blockquote|td|th)\s*>)', '', 'gi');
    s := regexp_replace(s, '<br\s*/?>', E'\n', 'gi');
    s := regexp_replace(s, '</(div|p|li|h[1-6]|blockquote|tr|pre)\s*>', E'\n', 'gi');
    s := regexp_replace(s, '</t[dh]\s*>', ' ', 'gi');
    s := regexp_replace(s, '<(div|p|li|ul|ol|h[1-6]|blockquote|tr|table|pre|hr)\y[^>]*>|</(ul|ol|table)\s*>', mark, 'gi');
    s := regexp_replace(s, '(^|\n)[ ' || mark || ']+', '\1', 'g');
    s := regexp_replace(s, mark || '[ ' || mark || ']*', E'\n', 'g');
    s := regexp_replace(s, '<[^>]*>', '', 'g');

    FOR one IN SELECT DISTINCT m[1] AS ref,
                      CASE WHEN m[2] = '' AND m[3] ~ '^[0-9]{1,7}$' THEN m[3]::bigint
                           WHEN m[2] <> '' AND length(m[3]) <= 6 THEN ('x' || lpad(m[3], 16, '0'))::bit(64)::bigint
                      END AS code
                 FROM regexp_matches(s, '(&#(x?)([0-9a-f]+);)', 'gi') AS m
    LOOP
        CONTINUE WHEN one.code IS NULL OR one.code < 1 OR one.code > 1114111 OR one.code BETWEEN 55296 AND 57343;
        s := replace(s, one.ref, chr(one.code::integer));
    END LOOP;
    s := replace(replace(replace(replace(replace(replace(s, '&nbsp;', ' '), '&lt;', '<'), '&gt;', '>'), '&quot;', '"'), '&#39;', ''''), '&amp;', '&');

    s := regexp_replace(s, ' *\n *', E'\n', 'g');
    s := regexp_replace(s, '\n{3,}', E'\n\n', 'g');
    RETURN btrim(s, E' \n');
END;
$$;

COMMENT ON FUNCTION mail.plain(text) IS 'html 的純文字版：區塊和 <br> 換成換行，其他標籤拿掉，字元參照換回字，連續的空白併成一個；清單上內文的開頭、搜尋、規則比對內文、簽名算字數用它。';

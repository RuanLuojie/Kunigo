-- html 的純文字版：清單上內文的開頭、搜尋、規則比對內文、簽名算字數都用它
--   原始碼裡的換行、連續的空白照 html 的規矩併成一個空白；註解、head、style、script、title 整段拿掉
--   區塊（段落、div、清單的一項、表格的一列）的頭尾和 <br> 換成換行，緊接在區塊結尾前面的 <br> 不算一行（編輯框的空行是 <div><br></div>）
--   其他標籤拿掉；&nbsp;、&lt;、&gt;、&quot;、&#39;、&amp; 和數字寫的字元參照換回字；空行最多連兩個，頭尾的空白和換行拿掉
CREATE FUNCTION mail.plain(html text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
    s text := html;
    mark constant text := chr(1);
    tag text;
    one record;
BEGIN
    -- 一段一段拿掉：Postgres 的規則式有括號分組時整段變成取最長，會從第一個 <style> 拿到最後一個 </style>，所以一種標籤一次、不分組
    s := regexp_replace(s, '<!--.*?-->', '', 'g');
    FOREACH tag IN ARRAY ARRAY['head', 'style', 'script', 'title'] LOOP
        s := regexp_replace(s, '<' || tag || '\y[^>]*?>.*?</' || tag || '\s*?>', '', 'gi');
    END LOOP;
    s := regexp_replace(s, '\s+', ' ', 'g');
    s := regexp_replace(s, '<br\s*/?>\s*(?=</(div|p|li|h[1-6]|blockquote|td|th)\s*>)', '', 'gi');
    s := regexp_replace(s, '<br\s*/?>', E'\n', 'gi');
    s := regexp_replace(s, '</(div|p|li|h[1-6]|blockquote|tr|pre)\s*>', E'\n', 'gi');
    s := regexp_replace(s, '</t[dh]\s*>', ' ', 'gi');
    -- 區塊的開頭、清單和表格的結尾：在一行的開頭不多一行，接在字後面才換行
    s := regexp_replace(s, '<(div|p|li|ul|ol|h[1-6]|blockquote|tr|table|pre|hr)\y[^>]*>|</(ul|ol|table)\s*>', mark, 'gi');
    s := regexp_replace(s, '(^|\n)[ ' || mark || ']+', '\1', 'g');
    s := regexp_replace(s, mark || '[ ' || mark || ']*', E'\n', 'g');
    s := regexp_replace(s, '<[^>]*>', '', 'g');

    -- 字元參照：數字寫的換回那個字（號碼不是字的照原樣留著），具名的只換常用的幾個，&amp; 最後換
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

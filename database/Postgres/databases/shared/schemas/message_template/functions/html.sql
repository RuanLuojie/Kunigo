-- HTML 轉義：放進信裡的字和值只當成字
CREATE OR REPLACE FUNCTION message_template.html(value text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT replace(replace(replace(replace(replace(replace(value, '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;'), '''', '&#39;'), '{', '&#123;');
$$;

COMMENT ON FUNCTION message_template.html(text) IS 'HTML 轉義（& < > " '' { 換成實體）：字裡寫的 {{{名稱}}} 不會被當成值。';

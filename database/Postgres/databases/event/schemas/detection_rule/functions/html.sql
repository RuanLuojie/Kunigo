-- HTML 轉義：信件範本以 {{{ }}} 原樣帶入變數
CREATE FUNCTION detection_rule.html(value text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT replace(replace(replace(replace(replace(value, '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;'), '''', '&#39;');
$$;

COMMENT ON FUNCTION detection_rule.html(value text) IS 'HTML 轉義（& < > " '' 轉為實體）；安全信的變數用。';

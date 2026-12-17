-- 解開網址編碼一次（%XX 換成那個位元組、+ 換成空白），跟 Cloudflare 的 url_decode() 一樣只解一層；空字元（%00）存不進文字，解開時拿掉；
-- 解出來的位元組照 LATIN1 讀，不會因為不是 UTF-8 而失敗；偵測規則只比英數字和符號，讀法不影響比對
CREATE FUNCTION detection_rule.url_decode(value text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT convert_from(COALESCE(string_agg(CASE WHEN s.part = '%00' THEN ''::bytea
                                                 WHEN s.part ~ '^%[0-9A-Fa-f]{2}$' THEN decode(substr(s.part, 2), 'hex')
                                                 ELSE convert_to(replace(s.part, '+', ' '), 'UTF8') END, ''::bytea ORDER BY s.n), ''::bytea), 'LATIN1')
      FROM (SELECT m[1] AS part, n FROM regexp_matches(value, '%[0-9A-Fa-f]{2}|[^%]+|%', 'g') WITH ORDINALITY AS r(m, n)) AS s;
$$;

COMMENT ON FUNCTION detection_rule.url_decode(value text) IS '解開網址編碼一次（%XX、+），偵測規則比對請求內容用；空的回空字串。';

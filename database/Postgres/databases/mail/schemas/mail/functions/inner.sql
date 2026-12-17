-- 一份 html 接在另一封信裡的那一段（回覆、轉寄時接在內文下面的原信）：整份文件（有 <body>）取 head 裡的樣式加上 body 裡面的內容，
--   不是整份文件的拿掉 <!doctype>、<html>、head，其他照原樣
CREATE FUNCTION mail.inner(html text) RETURNS text
    LANGUAGE sql IMMUTABLE STRICT
    AS $$
SELECT concat((SELECT string_agg(m[1], '') FROM regexp_matches(html, '<style\y[^>]*?>.*?</style\s*?>', 'gi') AS m),
              COALESCE((regexp_match(html, '<body\y[^>]*>(.*)</body\s*>', 'i'))[1],
                       regexp_replace(regexp_replace(regexp_replace(html, '<head\y[^>]*?>.*?</head\s*?>', '', 'gi'), '<style\y[^>]*?>.*?</style\s*?>', '', 'gi'), '<!doctype[^>]*>|</?html\y[^>]*>', '', 'gi')));
$$;

COMMENT ON FUNCTION mail.inner(text) IS '一份 html 接在另一封信裡的那一段：head 裡的樣式加上 body 裡面的內容；不是整份文件的拿掉 <!doctype>、<html>、head。';

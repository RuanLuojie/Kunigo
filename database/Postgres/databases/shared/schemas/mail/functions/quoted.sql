-- 回覆、轉寄一封信時接在下面的原信內文：html 拿掉會跑的東西、只留裡面那一段；沒有 html 的用純文字
CREATE OR REPLACE FUNCTION mail.quoted(letter uuid) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT concat(CASE WHEN c.html IS NULL THEN mail.text_html(m.text)
                   ELSE concat((SELECT string_agg(t[1], '') FROM regexp_matches(c.html, '<style\y[^>]*?>.*?</style\s*?>', 'gi') AS t),
                               COALESCE((regexp_match(c.html, '<body\y[^>]*>(.*)</body\s*>', 'i'))[1],
                                        regexp_replace(regexp_replace(regexp_replace(c.html, '<head\y[^>]*?>.*?</head\s*?>', '', 'gi'), '<style\y[^>]*?>.*?</style\s*?>', '', 'gi'), '<!doctype[^>]*>|</?html\y[^>]*>', '', 'gi')))
              END, '</div></div>')
  FROM mail.mail AS m
 CROSS JOIN LATERAL (SELECT mail.screen(m.html) AS html OFFSET 0) AS c
 WHERE m.id = letter;
$$;

COMMENT ON FUNCTION mail.quoted(uuid) IS '回覆、轉寄一封信（letter）時接在下面的原信內文，連同包住整段原信的結尾標籤：整份文件的 html 留 head 裡的樣式和 body 裡面的內容，不是整份文件的拿掉 <!doctype>、<html>、head；開頭的寄件者、日期、主旨由 vw_mail 接在前面。';

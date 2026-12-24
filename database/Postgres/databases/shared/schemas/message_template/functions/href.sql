-- 連結的網址：按鈕、連結、圖片連結目標
CREATE OR REPLACE FUNCTION message_template.href(one jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT CASE one ->> 'to'
               WHEN 'setup' THEN '{{{site}}}/setup?code={{{setup_code}}}'
               WHEN 'not_me' THEN '{{{site}}}/not-me?token={{{token}}}'
               WHEN 'site' THEN '{{{site}}}'
               WHEN 'support' THEN 'mailto:{{{support}}}'
               WHEN 'url' THEN message_template.html(one ->> 'url')
           END;
$$;

COMMENT ON FUNCTION message_template.href(jsonb) IS '一塊、一段字的 to 換成網址：setup 設定密碼、not_me 不是我、site 站台、support 寫信給客服、url 自己填的；沒有連結是空的。';

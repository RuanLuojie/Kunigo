-- 收短一段字：網址上的登入憑證拿掉，只留前面一段
CREATE OR REPLACE FUNCTION event_log.clip(content text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT left(regexp_replace(left(content, 4000), '((?:^|[?&])(code|token|state|password|secret|key)=)[^&#\s]*', '\1***', 'gi'), 2000);
$$;

COMMENT ON FUNCTION event_log.clip(text) IS '紀錄上留的那一段：前 2,000 個字；網址和「?」後面那段裡 code、token、state、password、secret、key 的值換成 ***。';

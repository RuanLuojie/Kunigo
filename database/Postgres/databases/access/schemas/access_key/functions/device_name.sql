-- 裝置名稱：瀏覽器、作業系統、型號，用「 · 」接起來；不帶版本號，瀏覽器更新後還是同一個名稱
-- 瀏覽器送了 Sec-CH-UA 就照它，沒送就從 User-Agent 認出瀏覽器和作業系統；兩樣都認不出時用拿掉版本號的 User-Agent
CREATE FUNCTION access_key.device_name(ua_brands text, platform text, model text, user_agent text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE(NULLIF(concat_ws(' · ',
               COALESCE(
                   (SELECT b.b[1] FROM regexp_matches(ua_brands, '"([^"]+)";v="', 'g') AS b(b)
                     WHERE b.b[1] !~ 'Not' ORDER BY (b.b[1] = 'Chromium') LIMIT 1),
                   CASE WHEN user_agent ~ 'Edg(A|iOS)?/' THEN 'Microsoft Edge'
                        WHEN user_agent ~ 'OPR/' THEN 'Opera'
                        WHEN user_agent ~ '(Firefox|FxiOS)/' THEN 'Firefox'
                        WHEN user_agent ~ '(Chrome|CriOS)/' THEN 'Google Chrome'
                        WHEN user_agent ~ 'Version/[0-9.]+.*Safari/' THEN 'Safari' END),
               COALESCE(
                   NULLIF(btrim(platform, '"'), ''),
                   CASE WHEN user_agent ~ 'Windows' THEN 'Windows'
                        WHEN user_agent ~ '(iPhone|iPad)' THEN 'iOS'
                        WHEN user_agent ~ 'Mac OS X' THEN 'macOS'
                        WHEN user_agent ~ 'Android' THEN 'Android'
                        WHEN user_agent ~ 'CrOS' THEN 'Chrome OS'
                        WHEN user_agent ~ 'Linux' THEN 'Linux' END),
               NULLIF(btrim(model, '"'), '')), ''),
           regexp_replace(user_agent, '/[0-9][0-9.]*', '', 'g'),
           '—');
$$;

COMMENT ON FUNCTION access_key.device_name(ua_brands text, platform text, model text, user_agent text) IS '裝置名稱（瀏覽器 · 作業系統 · 型號），不帶版本號；認不出來時用拿掉版本號的 User-Agent，都沒有是「—」。';

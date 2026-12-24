-- 沒有信時的字：清單一封也沒有時，照找的字、篩選、看的信件匣寫一句
CREATE OR REPLACE FUNCTION mail.blank_text(place text, find text, picked text, scope text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT CASE
           WHEN btrim(COALESCE(find, '')) = '' AND picked = 'unread' THEN '沒有未讀取的信'
           WHEN btrim(COALESCE(find, '')) <> '' OR COALESCE(picked, '') <> '' THEN '沒有符合的信'
           WHEN scope = 'all' THEN '所有信件匣都沒有信'
           ELSE COALESCE((SELECT b.blank_text FROM mail.vw_mail AS b WHERE b.type = 'box' AND b.box = place), '')
       END;
$$;

COMMENT ON FUNCTION mail.blank_text(text, text, text, text) IS 'WebMail 的清單一封也沒有時寫的那一句：place 是看的信件匣，find 是找的字，picked 是篩選的那一項，scope 是 all 時找所有信件匣。';

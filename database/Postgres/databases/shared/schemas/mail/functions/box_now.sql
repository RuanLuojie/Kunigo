-- 一個信件匣現在是哪一個：固定的、還在的資料夾是它自己；資料夾刪掉了，裡面的信算在刪除的郵件
CREATE OR REPLACE FUNCTION mail.box_now(code text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT CASE
           WHEN code = 'gone' OR EXISTS (SELECT 1 FROM mail.mail AS b WHERE b.type = 'box' AND b.box = code)
             OR EXISTS (SELECT 1 FROM mail.mail AS f WHERE f.id = CASE WHEN code ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN code::uuid END AND f.type = 'folder') THEN code
           ELSE 'deleted'
       END;
$$;

COMMENT ON FUNCTION mail.box_now(text) IS '一個信件匣的代號現在算哪一個：固定的和還在的資料夾是原來的代號，刪掉的資料夾是 deleted。信在哪一個信件匣（mail.letter_box）、WebMail 左邊看的是哪一個都照它。';

-- 一個信件匣的名稱：每個人都有的和自己開的資料夾都是它的名稱；永久刪除、找不到的資料夾是空的。
CREATE OR REPLACE FUNCTION mail.box_name(code text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT COALESCE((SELECT b.subject::text FROM mail.mail AS b WHERE b.type = 'box' AND b.box = code),
                (SELECT f.subject::text FROM mail.mail AS f
                  WHERE f.id = CASE WHEN code ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN code::uuid END AND f.type = 'folder'));
$$;

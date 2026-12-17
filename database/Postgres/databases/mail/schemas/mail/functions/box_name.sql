-- 一個信件匣的名稱：固定的五個照代號，自己開的資料夾是它的名稱；永久刪除、找不到的資料夾是空的。
CREATE FUNCTION mail.box_name(code text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT CASE code
           WHEN 'inbox' THEN '收件匣'
           WHEN 'drafts' THEN '草稿'
           WHEN 'sent' THEN '寄件備份'
           WHEN 'deleted' THEN '刪除的郵件'
           WHEN 'junk' THEN '垃圾郵件'
           ELSE (SELECT f.subject::text FROM mail.mail AS f
                  WHERE f.id = CASE WHEN code ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN code::uuid END AND f.type = 'folder')
       END;
$$;

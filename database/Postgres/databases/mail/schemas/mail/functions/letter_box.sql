-- 一封信現在在哪一個信件匣：最後一次搬到哪裡；沒搬過的照種類（收到的在收件匣、草稿在草稿、寄出的在寄件備份）；搬去的資料夾已經刪掉的，算在刪除的郵件。
CREATE FUNCTION mail.letter_box(letter uuid, kind text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT CASE
           WHEN w.moved IS NULL THEN CASE kind WHEN 'received' THEN 'inbox' WHEN 'draft' THEN 'drafts' ELSE 'sent' END
           WHEN w.moved IN ('inbox', 'drafts', 'sent', 'deleted', 'junk', 'gone') THEN w.moved
           WHEN w.moved !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN 'deleted'
           WHEN EXISTS (SELECT 1 FROM mail.mail AS f WHERE f.id = w.moved::uuid AND f.type = 'folder') THEN w.moved
           ELSE 'deleted'
       END
  FROM (SELECT (SELECT v.box FROM mail.mail AS v WHERE v.mail_id = letter AND v.type = 'move' ORDER BY v.created_at DESC, v.id DESC LIMIT 1) AS moved) AS w;
$$;

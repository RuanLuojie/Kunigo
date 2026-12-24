-- 照最後一次搬到哪裡算一封信在哪一個信件匣：沒搬過的照種類（收到的在收件匣、草稿在草稿、寄出的在寄件備份）；搬去的資料夾已經刪掉的，算在刪除的郵件
CREATE OR REPLACE FUNCTION mail.box_of(moved text, kind text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT CASE
           WHEN moved IS NOT NULL THEN mail.box_now(moved)
           WHEN kind = 'received' THEN 'inbox'
           WHEN kind = 'draft' THEN 'drafts'
           ELSE 'sent'
       END;
$$;

COMMENT ON FUNCTION mail.box_of(text, text) IS '一封信在哪一個信件匣：moved 是最後一次搬到哪裡（沒搬過是空的），kind 是哪一種信（received、draft、sent）。';

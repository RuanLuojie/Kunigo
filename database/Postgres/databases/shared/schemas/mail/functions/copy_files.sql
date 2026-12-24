-- 抄附件：讓轉寄新開的草稿帶著原信的附件，移除過的不抄
CREATE OR REPLACE FUNCTION mail.copy_files() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO mail.mail (type, mail_id, subject, size, attachments, account_id)
    SELECT 'file', NEW.id, f.subject, f.size,
           jsonb_build_array(jsonb_build_object('filename', COALESCE(f.subject, ''), 'content', COALESCE(f.attachments -> 0 ->> 'content', ''), 'content_type', COALESCE(f.attachments -> 0 ->> 'content_type', ''))),
           NEW.account_id
      FROM mail.mail AS f
      JOIN mail.vw_mail AS c ON c.type = 'compose' AND c.mail_id = NEW.mail_id AND c.kind = NEW.attachments ->> 'kind' AND c.file_id = f.mail_id
     WHERE f.type = 'file'
       AND f.id::text NOT IN (SELECT jsonb_array_elements_text(COALESCE(NEW.attachments -> 'skip', '[]'::jsonb)))
     ORDER BY f.created_at, f.id;

    NEW.attachments := NULL;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.copy_files() IS '寫進一份新開的草稿之前（觸發器 mail_copy_files）：照 attachments 的 {"kind", "skip"}，把這種開法帶著的原信附件（vw_mail 的 compose 那幾列的 file_id；只有轉寄有）抄成這份草稿底下的 file，skip 裡的不抄，attachments 清空。';

-- 移除附件：再存一次草稿時，說不要的附件從這份草稿拿掉
CREATE OR REPLACE FUNCTION mail.skip_files() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM mail.mail AS f
     WHERE f.type = 'file' AND f.mail_id = NEW.id
       AND f.id::text IN (SELECT jsonb_array_elements_text(NEW.attachments -> 'skip'));

    NEW.attachments := NULL;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.skip_files() IS '改一份草稿之前（觸發器 mail_skip_files）：把 attachments 的 {"skip"} 列的附件從這份草稿刪掉，attachments 清空。新開的草稿照 mail.copy_files。';

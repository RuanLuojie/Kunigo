-- 捨棄草稿：刪一份草稿時，掛在它底下的附件一起刪
CREATE OR REPLACE FUNCTION mail.drop_files() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM mail.mail WHERE type = 'file' AND mail_id = OLD.id;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION mail.drop_files() IS '一份草稿刪掉時（觸發器 mail_drop_files），掛在它底下的附件（file）一起刪。';

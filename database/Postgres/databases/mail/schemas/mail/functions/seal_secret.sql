-- 寫進來的 secret_plain 用 mail 庫的鑰匙鎖成 secret，明文不落地；寫的程式（站台、person 庫的觸發器）不用知道鑰匙
CREATE FUNCTION mail.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.secret_plain IS NOT NULL THEN
        NEW.secret := mail.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.mail_key'));
        NEW.secret_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.seal_secret() IS '寫進來的 secret_plain 用 mail 庫的鑰匙（app.mail_key）鎖成 secret，secret_plain 清空。';

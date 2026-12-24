-- 鎖密碼：寫進來的明文用 shared 庫的鑰匙鎖起來，明文不落地
CREATE OR REPLACE FUNCTION mail.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.secret_plain IS NOT NULL THEN
        NEW.secret := public.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.mail_key'));
        NEW.secret_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.seal_secret() IS '寫進來的 secret_plain 用 shared 庫的鑰匙（app.mail_key）鎖成 secret，secret_plain 清空。';

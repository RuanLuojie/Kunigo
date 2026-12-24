-- 鎖換新用的權杖：寫進來的明文用 shared 庫的鑰匙鎖起來，明文不落地
CREATE OR REPLACE FUNCTION sender.seal_refresh() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.refresh_plain IS NOT NULL THEN
        NEW.refresh := public.pgp_sym_encrypt(NEW.refresh_plain, current_setting('app.mail_key'));
        NEW.refresh_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION sender.seal_refresh() IS '寫進來的 refresh_plain 用 shared 庫的鑰匙（app.mail_key）鎖成 refresh，refresh_plain 清空。';

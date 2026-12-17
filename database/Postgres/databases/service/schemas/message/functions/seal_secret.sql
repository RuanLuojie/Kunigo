-- 寫進來的 secret_plain 用 service 庫的鑰匙鎖成 secret，明文不落地
CREATE FUNCTION message.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.secret_plain IS NOT NULL THEN
        NEW.secret := request.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.service_key'));
        NEW.secret_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION message.seal_secret() IS '寫進 message 的 secret_plain 用 service 庫的鑰匙（app.service_key）鎖成 secret，secret_plain 清空。';

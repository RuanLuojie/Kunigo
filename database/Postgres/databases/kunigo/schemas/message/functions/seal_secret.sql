-- 鎖住密碼：傳來的帳密密碼用 kunigo 庫的鑰匙鎖好才存，明文不落地
CREATE OR REPLACE FUNCTION message.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.secret_plain IS NOT NULL THEN
        NEW.secret := public.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.service_key'));
        NEW.secret_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION message.seal_secret() IS '寫進 message 的 secret_plain 用 kunigo 庫的鑰匙（app.service_key）鎖成 secret，secret_plain 清空。';

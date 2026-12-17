-- 寫進來的 secret_plain 用 edge 庫的鑰匙鎖成 secret，明文不落地
CREATE FUNCTION connection.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.secret_plain IS NOT NULL THEN
        NEW.secret := connection.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.edge_key'));
        NEW.secret_plain := NULL;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION connection.seal_secret() IS '寫進來的 secret_plain 用 edge 庫的鑰匙（app.edge_key）鎖成 secret，secret_plain 清空。';

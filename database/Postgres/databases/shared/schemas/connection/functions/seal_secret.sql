-- 鎖權杖：寫進來的明文權杖用 shared 庫的鑰匙鎖起來，明文不落地
CREATE OR REPLACE FUNCTION connection.seal_secret() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.secret := COALESCE(public.pgp_sym_encrypt(NEW.secret_plain, current_setting('app.edge_key')), NEW.secret);
    NEW.refresh := COALESCE(public.pgp_sym_encrypt(NEW.refresh_plain, current_setting('app.edge_key')), NEW.refresh);
    NEW.secret_plain := NULL;
    NEW.refresh_plain := NULL;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION connection.seal_secret() IS '寫進來的 secret_plain、refresh_plain 用 shared 庫的鑰匙（app.edge_key）鎖成 secret、refresh，明文清空。';

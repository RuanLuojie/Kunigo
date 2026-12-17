-- 密碼更換時刻：password_hash 改變時記下。
CREATE FUNCTION principal.stamp_password_changed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.password_changed_at := now();
    RETURN NEW;
END;
$$;


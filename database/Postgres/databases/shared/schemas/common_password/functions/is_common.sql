-- 是不是常見密碼：設密碼時擋掉一猜就中的
CREATE OR REPLACE FUNCTION common_password.is_common(password text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM common_password.vw_common_password AS c WHERE c.type = 'common' AND c.value = lower($1));
$$;

COMMENT ON FUNCTION common_password.is_common(text) IS '這一組密碼在最常見的 10 萬個密碼裡就回 true，大小寫不同也算。';

GRANT EXECUTE ON FUNCTION common_password.is_common(text) TO kunigo;

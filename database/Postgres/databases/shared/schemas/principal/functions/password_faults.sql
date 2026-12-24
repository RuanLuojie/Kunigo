-- 密碼的規則：設密碼、第一次使用填的兩格密碼哪裡要改
CREATE OR REPLACE FUNCTION principal.password_faults(password text, again text) RETURNS TABLE(field text, message text)
    LANGUAGE sql STABLE
    AS $$
    SELECT f.field, f.message
      FROM (VALUES ('password', '密碼至少 6 碼', char_length(COALESCE($1, '')) < 6),
                   ('again', '兩次密碼不一樣', $1 IS DISTINCT FROM $2),
                   ('password', '這組密碼太多人用，很容易被猜到，換一組', common_password.is_common($1))) AS f(field, message, wrong)
     WHERE f.wrong;
$$;

COMMENT ON FUNCTION principal.password_faults(text, text) IS '兩格密碼哪裡要改，一格一列：field 是那一格（password、again），message 是給本人看的字；都對沒有列。';

GRANT EXECUTE ON FUNCTION principal.password_faults(text, text) TO kunigo;

-- 本人用設定連結設密碼：權杖對到一條還沒用過、沒過期、人員還有效的設定連結，才把密碼換成這一組（bcrypt 的印鑑樣本），回傳他的公司信箱；
-- 對不到就擋下。連結算用掉，是站台接著用它核准這台裝置的那一刻（access 庫一列 approve，核准者是這個權杖）
CREATE FUNCTION principal.set_password(code text, password text) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    owner text;
    account text;
BEGIN
    SELECT (v.employee_no)::text INTO owner FROM access_key.vw_access AS v
     WHERE (v.type)::text = 'setup' AND (v.code)::text = set_password.code AND v.active;
    IF owner IS NULL THEN
        RAISE EXCEPTION '這條連結不能用了：已經用過、過期或重發了，請找管理員重發一條';
    END IF;

    UPDATE principal.principal
       SET password_hash = principal.crypt(password, principal.gen_salt('bf', 10))
     WHERE (type)::text = 'user' AND (employee_no)::text = owner
    RETURNING (email)::text INTO account;
    RETURN account;
END;
$$;

COMMENT ON FUNCTION principal.set_password(text, text) IS '本人用設定連結設密碼：權杖對到還沒用過、沒過期的設定連結才換成這一組密碼，回傳公司信箱；對不到時擋下，錯誤訊息是給本人看的字。';

GRANT EXECUTE ON FUNCTION principal.set_password(text, text) TO kunigo;

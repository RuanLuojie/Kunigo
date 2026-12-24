-- 用設定連結設密碼：讓人員設好密碼（bcrypt 的印鑑樣本），同時記下這次登入、核准這台裝置
CREATE OR REPLACE FUNCTION principal.set_up(code text, password text, login jsonb) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    owner text := (SELECT (v.employee_no)::text FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'setup' AND (v.code)::text = set_up.code AND v.active);
    account text;
BEGIN
    PERFORM public.refuse(CASE WHEN owner IS NULL THEN '這條連結不能用了：已經用過、過期或重發了，請找管理員重發一條' END);
    PERFORM public.refuse(VARIADIC ARRAY(SELECT f.message FROM principal.password_faults(set_up.password, set_up.password) AS f));

    UPDATE principal.principal
       SET password_hash = public.crypt(set_up.password, public.gen_salt('bf', 10))
     WHERE (type)::text = 'user' AND (employee_no)::text = owner
    RETURNING (email)::text INTO account;

    PERFORM access_key.join_device(owner, account, login, set_up.code);
END;
$$;

COMMENT ON FUNCTION principal.set_up(text, text, jsonb) IS '用設定連結設密碼、登入、核准這台裝置，一次做完：code 是連結上的權杖，password 是本人打的密碼，login 是站台整理好的那一筆登入（同 access_key.join_device）；連結是誰的就設誰的密碼，不用公司信箱找人；連結不能用、密碼不合規則時擋下，訊息是給本人看的字。';

GRANT EXECUTE ON FUNCTION principal.set_up(text, text, jsonb) TO kunigo;

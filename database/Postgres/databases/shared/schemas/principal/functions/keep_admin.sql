-- 至少一位管理員：一次改動全部寫完時，登得進來、改得了角色的人一位都沒有就整個不做
CREATE OR REPLACE FUNCTION principal.keep_admin() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('principal.keep_admin'));
    PERFORM public.refuse(
        CASE WHEN NOT EXISTS (SELECT 1 FROM principal.admins())
             THEN '這樣做完就沒有管理員了，沒有人能再改人員和角色；先讓另一位人員當管理員，等他設好密碼再做'
                  || CASE WHEN (NEW.type)::text = 'password' THEN '；要換自己的密碼，按「發設定連結」' ELSE '' END END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.keep_admin() IS '停用、刪除、更換密碼，換了角色、所屬組織、可用功能之後（觸發器 principal_keep_admin，整個交易寫完才看）：管理員（principal.admins）一位都沒有就擋下，錯誤訊息是給使用者看的字。一次只讓一個交易看，兩個人同時停用對方時，後面那個看得到前面做完的樣子。';

-- 登入時比對密碼：打的密碼用存著的 bcrypt 印鑑樣本再算一次，一樣就是對了；信箱對不到沒停用、沒刪除的人、還沒有密碼都是不對
CREATE FUNCTION access_key.password_matches(account text, password text) RETURNS boolean LANGUAGE sql STABLE AS $$
    SELECT COALESCE((SELECT u.password_hash = access_key.crypt(password, u.password_hash)
                       FROM principal.principal AS u
                      WHERE (u.type)::text = 'user' AND (u.email)::text = lower(trim(account)) AND u.password_hash LIKE '$2%'
                        -- 停用、刪除的人不算：同一個公司信箱刪掉後重新申請，比對的是現在這個人
                        AND NOT EXISTS (SELECT 1 FROM principal.principal AS e WHERE (e.type)::text IN ('suspend', 'delete') AND e.parent_nos @> ARRAY[(u.employee_no)::text])
                      LIMIT 1), false);
$$;

COMMENT ON FUNCTION access_key.password_matches(text, text) IS '登入時比對密碼：信箱對到的人員（停用、刪除的不算），打的密碼照 bcrypt 算出來跟存著的一樣就回 true；對不到人、沒有密碼回 false。';

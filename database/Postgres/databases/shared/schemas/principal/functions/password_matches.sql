-- 比對密碼：登入時確認打的密碼和存著的一樣
CREATE OR REPLACE FUNCTION principal.password_matches(account text, password text) RETURNS boolean LANGUAGE sql STABLE AS $$
    SELECT COALESCE((SELECT u.password_hash = public.crypt(password, u.password_hash)
                       FROM principal.principal AS u
                      WHERE (u.type)::text = 'user' AND (u.email)::text = lower(trim(account)) AND u.password_hash LIKE '$2%'
                        AND NOT EXISTS (SELECT 1 FROM principal.stopped() AS e WHERE e.no = (u.employee_no)::text)
                      LIMIT 1), false);
$$;

COMMENT ON FUNCTION principal.password_matches(text, text) IS '登入時比對密碼：信箱對到的人員（停用、刪除的不算），打的密碼照 bcrypt 算出來跟存著的一樣就回 true；對不到人、沒有密碼回 false。';

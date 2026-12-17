-- 辦好（ready）、發設定連結（join）、更換密碼（password）寫進來時，資料庫發一條設定連結給本人：
--   設定連結：access 庫一列 setup，權杖隨機 32 位十六進位，7 天後到期；只有這個人最新的一條能用，舊的由 vw_access 算成失效
--   本人用連結自己設密碼，打開連結的那台裝置同時加入；管理員看不到密碼
--   ready：還沒有密碼的人才發，排歡迎信（account_welcome）
--   join：排「新的設定連結」（setup_renewed）；舊密碼在本人用新連結設好之前照常能用
--   password：舊密碼馬上不能用（印鑑樣本清空，password_changed_at 記成現在，之前登入的裝置都登出），排「登入密碼已換新」（password_renewed）；
--             那一列的 description 是信裡要多帶的變數（JSON，例：換新的原因 reason、reason_short）
-- 信裡的權杖鎖在 mail 庫的信裡；沒接寄信的，信排著，管理員從人員面板拿同一條連結交給本人
CREATE FUNCTION principal.issue_setup() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target principal.principal%ROWTYPE;
    code text := replace(gen_random_uuid()::text, '-', '');
    until timestamptz := now() + interval '7 days';
    letter uuid := gen_random_uuid();
BEGIN
    SELECT * INTO target FROM principal.principal
     WHERE (type)::text = 'user' AND (employee_no)::text = NEW.parent_nos[1];
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;
    IF (NEW.type)::text = 'ready' AND target.password_hash IS NOT NULL THEN
        RETURN NULL;
    END IF;

    IF (NEW.type)::text = 'password' THEN
        UPDATE principal.principal SET password_hash = NULL WHERE id = target.id;
    END IF;

    INSERT INTO access_key.access_key (type, owner_no, code, expires_at)
    VALUES ('setup', target.employee_no, code, until);

    -- 排信；信的編號記在這一列事件上，看得到這次的信寄出去了沒
    INSERT INTO mail.mail (id, recipients, template_id, template_variables, secret_plain)
    VALUES (letter, ARRAY[COALESCE(target.forward_to, target.email)::text],
            CASE (NEW.type)::text WHEN 'ready' THEN 'account_welcome' WHEN 'join' THEN 'setup_renewed' ELSE 'password_renewed' END,
            jsonb_build_object('name', target.name, 'account', target.email,
                               'sent_at', to_char(now() AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'),
                               'expires', to_char(until AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))
                || CASE WHEN (NEW.type)::text = 'password' AND NEW.description IS NOT NULL THEN (NEW.description)::jsonb ELSE '{}'::jsonb END,
            jsonb_build_object('setup_code', code)::text);
    UPDATE principal.principal SET mail_id = letter WHERE id = NEW.id;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.issue_setup() IS '辦好（ready）、發設定連結（join）、更換密碼（password）寫進來時，發一條設定連結（舊的、還沒用過的一起失效）、更換密碼時讓舊密碼馬上不能用，排歡迎信、新的設定連結或「登入密碼已換新」。';

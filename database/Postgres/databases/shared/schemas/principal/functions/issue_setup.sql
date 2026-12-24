-- 發設定連結：辦好、發設定連結、更換密碼時發一條設定連結給本人
CREATE OR REPLACE FUNCTION principal.issue_setup() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target principal.principal%ROWTYPE;
    code text := replace(gen_random_uuid()::text, '-', '');
    until timestamptz := now() + interval '7 days';
    letter uuid;
    before record;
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

    PERFORM access_key.issue_key('setup', target.employee_no, code, until);

    letter := mail.queue(COALESCE(target.forward_to, target.email)::text,
            CASE (NEW.type)::text WHEN 'ready' THEN 'account_welcome' WHEN 'join' THEN 'setup_renewed' ELSE 'password_renewed' END,
            jsonb_build_object('name', target.name, 'account', target.email,
                               'sent_at', to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
                               'expires', to_char(until AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))
                || CASE WHEN (NEW.type)::text = 'password' THEN jsonb_build_object('reason_short', '系統管理員更換') ELSE '{}'::jsonb END,
            jsonb_build_object('setup_code', code));
    UPDATE principal.principal SET mail_id = letter WHERE id = NEW.id;

    SELECT * INTO before FROM access_key.mailbox_first((target.employee_no)::text);
    IF lower(before.email) <> lower(COALESCE(target.forward_to, target.email)) THEN
        PERFORM mail.queue(before.email, 'account_setup_elsewhere',
                           jsonb_build_object('name', target.name, 'event', CASE (NEW.type)::text WHEN 'password' THEN '更換密碼，發了設定連結' ELSE '發了設定連結' END,
                                              'actor', principal.actor_name(), 'address', principal.mask_address(COALESCE(target.forward_to, target.email)),
                                              'time', to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), 'token', before.token));
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.issue_setup() IS '辦好（ready）、發設定連結（join）、更換密碼（password）寫進來時，發一條設定連結（舊的、還沒用過的一起失效）、更換密碼時讓舊密碼馬上不能用，排歡迎信、新的設定連結或「登入密碼已換新」；7 天內換過本人信箱的，另外排一封安全信到換之前的信箱，信裡沒有設定連結。';

-- 對現在符合一條規則的信做一次它的動作：建立、儲存規則時勾了「同時套用到現在符合的信」由站台呼叫；只做收件匣和自己開的資料夾裡、收到的信
--   照呼叫的人的權限跑，Row-Level Security 一樣擋，只做得到自己的規則、自己的信；回做了幾封
CREATE FUNCTION mail.apply_rule(rule_id uuid) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE
    rule record;
    letter uuid;
    done integer := 0;
BEGIN
    SELECT r.id, r.account_id, r.headers INTO rule FROM mail.mail AS r WHERE r.id = rule_id AND r.type = 'rule';

    IF NOT FOUND THEN
        RETURN 0;
    END IF;

    FOR letter IN SELECT mail.rule_letters(rule.headers -> 'when')
    LOOP
        PERFORM mail.rule_do(letter, rule.account_id, rule.id, rule.headers -> 'then');
        done := done + 1;
    END LOOP;

    RETURN done;
END;
$$;

COMMENT ON FUNCTION mail.apply_rule(uuid) IS '對現在符合一條規則的信（收件匣和自己開的資料夾裡、收到的信）做一次它的動作，回做了幾封；建立、儲存規則時勾了「同時套用到現在符合的信」時呼叫。';

-- 信進收件匣時照收信的人的規則做：照建立的順序一條一條比，符合的都做（動作照 rule_do 寫）
--   進收件匣的信：收到的信寫進來的時候；按「不是垃圾郵件」等從垃圾郵件搬回收件匣的時候（規則自己寫的搬動不算，免得一直比下去）
--   觸發器在交易結束前才跑，收到的信的附件那幾列已經寫好，「有附件」才比得到；照呼叫的人的權限跑，Row-Level Security 一樣擋
CREATE FUNCTION mail.apply_rules() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    letter uuid := CASE NEW.type WHEN 'received' THEN NEW.id ELSE NEW.mail_id END;
    rule record;
BEGIN
    IF NEW.type = 'move' AND COALESCE((SELECT p.box FROM mail.mail AS p
                                        WHERE p.mail_id = letter AND p.type = 'move' AND (p.created_at, p.id) < (NEW.created_at, NEW.id)
                                        ORDER BY p.created_at DESC, p.id DESC
                                        LIMIT 1), '') <> 'junk' THEN
        RETURN NULL;
    END IF;

    FOR rule IN
        SELECT r.id, r.headers -> 'then' AS acts
          FROM mail.mail AS r
         WHERE r.type = 'rule'
           AND r.account_id = NEW.account_id
           AND mail.rule_fits(letter, r.headers -> 'when')
         ORDER BY r.created_at, r.id
    LOOP
        PERFORM mail.rule_do(letter, NEW.account_id, rule.id, rule.acts);
    END LOOP;

    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION mail.apply_rules() IS '信進收件匣時（觸發器 mail_apply_rules：收到的信寫進來、從垃圾郵件搬回收件匣）照收信的人的規則做：照建立的順序比，符合的都做；比對照 rule_fits、動作照 rule_do。';

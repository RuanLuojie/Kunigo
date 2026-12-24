-- 停用、刪除通知：停用、刪除時排通知信到本人信箱
CREATE OR REPLACE FUNCTION principal.queue_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target principal.principal%ROWTYPE;
    letter uuid;
    template text := (SELECT k.rule ->> 'mail' FROM principal.principal AS k WHERE (k.type)::text = 'stop' AND (k.code)::text = (NEW.type)::text);
BEGIN
    FOR target IN
        SELECT * FROM principal.principal
         WHERE (type)::text = 'user' AND (employee_no)::text = ANY (NEW.parent_nos) AND forward_to IS NOT NULL AND template IS NOT NULL
    LOOP
        letter := mail.queue((target.forward_to)::text,
                template,
                jsonb_build_object('name', target.name, 'account', target.email,
                                   'sent_at', to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI')));
        UPDATE principal.principal SET mail_id = letter WHERE id = NEW.id;
    END LOOP;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.queue_notice() IS '停用、刪除寫進來時，照那一種停用寫的信件範本（stop 那一列 rule 的 mail）排通知信到那個人的本人信箱；指到角色、組織、沒有本人信箱的人，或那一種沒有寫範本的不寄。';

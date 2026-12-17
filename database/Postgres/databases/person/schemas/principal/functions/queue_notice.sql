-- 停用（suspend）、刪除（delete）寫進來時，排通知信到被指到的人的本人信箱：停用寄 account_disabled，刪除寄 account_deleted
-- 指到的是角色、組織，或那個人沒有本人信箱，就不寄；信的編號記在這一列事件上，看得到這次的信寄出去了沒
CREATE FUNCTION principal.queue_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target principal.principal%ROWTYPE;
    letter uuid;
BEGIN
    FOR target IN
        SELECT * FROM principal.principal
         WHERE (type)::text = 'user' AND (employee_no)::text = ANY (NEW.parent_nos) AND forward_to IS NOT NULL
    LOOP
        letter := gen_random_uuid();
        INSERT INTO mail.mail (id, recipients, template_id, template_variables)
        VALUES (letter, ARRAY[(target.forward_to)::text],
                CASE WHEN (NEW.type)::text = 'suspend' THEN 'account_disabled' ELSE 'account_deleted' END,
                jsonb_build_object('name', target.name, 'account', target.email,
                                   'status', CASE WHEN (NEW.type)::text = 'suspend' THEN '停用' ELSE '刪除' END));
        UPDATE principal.principal SET mail_id = letter WHERE id = NEW.id;
    END LOOP;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.queue_notice() IS '停用、刪除寫進來時，排停用或刪除通知信到那個人的本人信箱；指到角色、組織或沒有本人信箱的人不寄。';

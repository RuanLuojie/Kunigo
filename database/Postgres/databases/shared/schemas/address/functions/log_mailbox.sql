-- 註冊用信箱的紀錄：管理員開、修改、刪除一個註冊用信箱，和把刪除復原，各記一筆
CREATE OR REPLACE FUNCTION address.log_mailbox() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    line record;
BEGIN
    IF TG_OP = 'DELETE' THEN
        line := OLD;
    ELSE
        line := NEW;
    END IF;

    IF line.type = 'mailbox' THEN
        PERFORM event_log.log_change('mailbox', (NEW.id)::text, (NEW.local_part)::text || '@' || (NEW.domain)::text, CASE WHEN TG_OP = 'INSERT' THEN 'create' ELSE 'update' END, jsonb_build_array(
            jsonb_build_object('name', '使用人',
                'from', COALESCE((SELECT p.name FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND (p.employee_no)::text = (OLD.employee_no)::text LIMIT 1), ''),
                'to', COALESCE((SELECT p.name FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND (p.employee_no)::text = (NEW.employee_no)::text LIMIT 1), '')),
            jsonb_build_object('name', '用途', 'from', COALESCE(OLD.note, ''), 'to', COALESCE(NEW.note, ''))));
    ELSE
        PERFORM event_log.log_change('mailbox',
            (SELECT (b.id)::text FROM address.address AS b WHERE (b.type)::text = 'mailbox' AND (b.domain)::text = (line.domain)::text AND (b.local_part)::text = (line.local_part)::text ORDER BY b.created_at DESC LIMIT 1),
            (line.local_part)::text || '@' || (line.domain)::text, CASE WHEN TG_OP = 'DELETE' THEN 'restore' ELSE 'delete' END, '[]'::jsonb);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION address.log_mailbox() IS '登入的人自己寫進、改、刪掉一列時記一筆紀錄，記在那一個註冊用信箱：mailbox 是新增或修改（使用人、用途各從什麼改成什麼）；mailbox_delete 是刪除，刪掉這一列是復原。';

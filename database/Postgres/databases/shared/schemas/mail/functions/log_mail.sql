-- 信件的紀錄：管理員要一封信重寄，記一筆
CREATE OR REPLACE FUNCTION mail.log_mail() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('mail', (NEW.mail_id)::text, COALESCE((SELECT m.subject FROM mail.mail AS m WHERE m.id = NEW.mail_id), ''), 'retry', '[]'::jsonb);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION mail.log_mail() IS '登入的人自己寫進一列 retry 時，在那一封信記一筆紀錄：重寄。';

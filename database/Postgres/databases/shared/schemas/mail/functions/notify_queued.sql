-- 叫醒寄信程式：信寫進來 → mail_queued，Kunigo.MailJob 查 vw_mail 寄出。
CREATE OR REPLACE FUNCTION mail.notify_queued() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_notify(TG_ARGV[0], '');
    RETURN NULL;
END;
$$;

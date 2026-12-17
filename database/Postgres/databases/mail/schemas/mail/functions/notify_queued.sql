-- 叫醒寄信程式：信寫進來 → mail_queued，Kunigo.MailJob 查 vw_mail 寄出。
-- 通道名稱由觸發器參數帶入；通知不帶內容，同一交易內相同通知只送一次。
CREATE FUNCTION mail.notify_queued() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_notify(TG_ARGV[0], '');
    RETURN NULL;
END;
$$;


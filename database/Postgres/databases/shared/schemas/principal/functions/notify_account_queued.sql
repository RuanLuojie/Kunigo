-- 叫醒 EdgeJob：有人申辦、第一次設密碼、停用、刪除、本人登入成功，或註冊用信箱有變動時通知 Kunigo.EdgeJob
CREATE OR REPLACE FUNCTION principal.notify_account_queued() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('account_queued', '');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.notify_account_queued() IS '叫醒 Kunigo.EdgeJob（通道 account_queued）：有人申辦、第一次設密碼（排了歡迎信）、停用、刪除、本人登入成功，或註冊用信箱新增、修改、刪除、復原；通知不帶內容。';

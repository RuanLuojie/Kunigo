-- 叫醒 Kunigo.EdgeJob：新增人員、第一次設密碼（排了歡迎信）、停用、刪除、本人登入成功時送 account_queued；要做的由它查 edge 庫的 vw_address。通知不帶內容。
CREATE FUNCTION access_key.notify_account_queued() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('account_queued', '');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION access_key.notify_account_queued() IS '叫醒 Kunigo.EdgeJob（通道 account_queued）：有人申辦、第一次設密碼（排了歡迎信）、停用、刪除或本人登入成功；通知不帶內容。';

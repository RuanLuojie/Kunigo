-- 叫醒 Kunigo.EdgeJob：黑名單變了
CREATE FUNCTION block_list.notify_block_changed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('block_changed', '');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION block_list.notify_block_changed() IS 'block_list 裡 Cloudflare 看得到的種類（ip、network、country、user_agent、path）新增、改動、刪除後叫醒 Kunigo.EdgeJob，把黑名單同步到 Cloudflare；同一個交易裡的通知合併成一則。';

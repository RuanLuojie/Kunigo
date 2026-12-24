-- 叫醒 Kunigo.EdgeJob：要放上 Cloudflare 的內容變了（黑名單、偵測規則、連線、站台網址、登入頁）
CREATE OR REPLACE FUNCTION block_list.notify_block_changed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('block_changed', '');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION block_list.notify_block_changed() IS '要放上 Cloudflare 的內容變了：黑名單、偵測規則、Cloudflare 的連線、站台網址、登入頁的位置寫進來時叫醒 Kunigo.EdgeJob；同一個交易裡的通知合併成一則。';

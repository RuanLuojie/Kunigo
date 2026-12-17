-- 叫醒站台：對話裡多了一件事或少了一件事（傳、改、刪、釘選、建群組、復原刪除）
-- 通知的內容是「群組編號|看得到的人的帳號編號（逗號隔開）」；跟一個人的對話群組編號是空的；同一個交易裡一樣的通知合併成一則
CREATE FUNCTION message.notify_message() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    changed record;
BEGIN
    IF TG_OP = 'DELETE' THEN
        changed := OLD;
    ELSE
        changed := NEW;
    END IF;
    PERFORM pg_notify('message_changed',
        COALESCE((CASE WHEN (changed.type)::text = 'group' THEN changed.id ELSE changed.room_id END)::text, '') || '|' || array_to_string(changed.member_ids, ','));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION message.notify_message() IS 'message 新增一列、刪掉一列之後（觸發器 message_notify）：在 message_changed 通道叫醒站台，內容是「群組編號|看得到的人」，站台照它推給開著通訊的那幾位。';

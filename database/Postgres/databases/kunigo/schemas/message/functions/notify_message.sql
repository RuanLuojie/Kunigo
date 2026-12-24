-- 訊息變動通知：多了、少了一列時叫醒站台，讓開著通訊的人即時看到
CREATE OR REPLACE FUNCTION message.notify_message() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    changed record;
BEGIN
    IF TG_OP = 'DELETE' THEN
        changed := OLD;
    ELSE
        changed := NEW;
    END IF;
    PERFORM pg_notify('message_changed', (
        SELECT jsonb_object_agg(k.uid, CASE WHEN (changed.type)::text = 'group' THEN 'g' || changed.id
                                            WHEN changed.room_id IS NOT NULL THEN 'g' || changed.room_id
                                            ELSE 'p' || COALESCE((SELECT o.uid FROM unnest(changed.member_ids) AS o(uid) WHERE o.uid <> k.uid LIMIT 1), k.uid) END)::text
          FROM unnest(changed.member_ids) AS k(uid)));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION message.notify_message() IS 'message 新增一列、刪掉一列之後（觸發器 message_notify）：在 message_changed 通道叫醒站台，內容是 JSON：看得到的每一位的帳號編號對到他畫面上那個對話的代號（room_key），站台照它推給開著通訊的那幾位。';

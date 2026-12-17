-- 一封收到的信看過了沒：最後一筆是 read 就是看過了；沒有紀錄、最後一筆是 unread（標成未讀取）都是還沒看。
CREATE FUNCTION mail.letter_state(letter uuid) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT COALESCE((SELECT r.type::text FROM mail.mail AS r WHERE r.mail_id = letter AND r.type IN ('read', 'unread') ORDER BY r.created_at DESC, r.id DESC LIMIT 1), 'unread');
$$;

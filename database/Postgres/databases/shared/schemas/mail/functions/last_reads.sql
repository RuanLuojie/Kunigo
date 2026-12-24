-- 每一封收到的信最後一次是看過了還是標成未讀取
CREATE OR REPLACE FUNCTION mail.last_reads() RETURNS TABLE (mail_id uuid, type text)
    LANGUAGE sql STABLE
    AS $$
SELECT DISTINCT ON (r.mail_id) r.mail_id, r.type::text FROM mail.mail AS r WHERE r.type IN ('read', 'unread') ORDER BY r.mail_id, r.created_at DESC, r.id DESC;
$$;

COMMENT ON FUNCTION mail.last_reads() IS '每一封收到的信最後一次是 read 還是 unread（沒看過的沒有這一列）；一封信看過了沒（mail.rule_do、vw_mail）都照它。';

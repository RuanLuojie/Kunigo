-- 寄出的信：寄件服務收下一封信時，記一筆誰寄的、寄給幾個人
CREATE OR REPLACE FUNCTION mail.log_sent() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.record(jsonb_build_object(
        'type', 'mail_out',
        'employee_no', (SELECT p.employee_no FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND p.id = m.account_id),
        'sender', mail.bare(COALESCE(m.sender, (SELECT (b.sender)::text FROM brand.vw_brand AS b LIMIT 1))),
        'subject', m.subject,
        'attachments', (SELECT jsonb_agg(jsonb_build_object('name', f.subject, 'type', f.attachments -> 0 ->> 'content_type', 'size', f.size)) FROM mail.mail AS f WHERE f.mail_id = m.mail_id AND (f.type)::text = 'file'),
        'recipient_count', COALESCE(cardinality(m.recipients), 0) + COALESCE(cardinality(m.cc), 0) + COALESCE(cardinality(m.bcc), 0)))
      FROM mail.mail AS m WHERE m.id = NEW.mail_id;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION mail.log_sent() IS '寫進一列 result、outcome 是 sent 時，在事件紀錄記一筆 mail_out：誰寄的（Kunigo 自己排的信是空的）、寄件人的信箱、主旨、附件的檔名、種類、大小、寄給幾個人。';

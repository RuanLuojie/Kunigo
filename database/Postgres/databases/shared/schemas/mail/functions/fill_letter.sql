-- 照範本寫好：排進一封系統信的那一刻把範本現在的主旨和內容抄進去，範本之後改了也不影響這一封
CREATE OR REPLACE FUNCTION mail.fill_letter() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    SELECT replace(t.title, '{{{product}}}', s.style ->> 'product'), t.html INTO STRICT NEW.subject, NEW.html
      FROM message_template.vw_message_template AS t
      JOIN message_template.vw_message_template AS s ON s.type = 'style' AND s.code = 'common'
     WHERE t.type = 'letter' AND t.code = NEW.template_id;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.fill_letter() IS '照範本排的信寫進來之前（觸發器 mail_fill_letter）：抄下範本現在的主旨和內容，值還是 {{{代號}}}，寄的時候才套。';

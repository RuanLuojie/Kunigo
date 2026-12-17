-- 信件範本：啟用中的信一種一列；排信的一方照代碼查主旨與寄件人。
CREATE VIEW message_template.vw_mail_template WITH (security_invoker = true) AS
 SELECT code,
    title,
    template_id,
    sender
   FROM message_template.message_template t
  WHERE (((channel)::text = 'email'::text) AND is_active);

COMMENT ON VIEW message_template.vw_mail_template IS '啟用中的信件範本，一種信一列。';

COMMENT ON COLUMN message_template.vw_mail_template.code IS '範本代碼，例 account_device_added。';

COMMENT ON COLUMN message_template.vw_mail_template.title IS '信件主旨。';

COMMENT ON COLUMN message_template.vw_mail_template.template_id IS '以前在 Resend 後台的範本編號；舊的資料用它對回範本。';

COMMENT ON COLUMN message_template.vw_mail_template.sender IS '寄件人，可寫成「名稱 <信箱>」。';

GRANT SELECT ON message_template.vw_mail_template TO kunigo;

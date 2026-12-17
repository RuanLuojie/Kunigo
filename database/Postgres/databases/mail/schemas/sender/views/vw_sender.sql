-- 寄件服務，密碼或金鑰解開給 Worker 用
CREATE VIEW sender.vw_sender WITH (security_invoker = true) AS
SELECT s.id,
       s.type,
       s.position,
       s.name,
       s.host,
       s.port,
       s.username,
       mail.pgp_sym_decrypt(s.secret, current_setting('app.mail_key')) AS secret,
       s.is_active,
       s.created_at,
       s.updated_at
  FROM sender.sender AS s
 ORDER BY s.position, s.id;

COMMENT ON VIEW sender.vw_sender IS '寄件服務，一個一列，照試的順序排；secret 是解開的密碼或 API 金鑰。';

COMMENT ON COLUMN sender.vw_sender.secret IS '[smtp] 登入 SMTP 的密碼、[resend] API 金鑰，解開的原文。';

GRANT SELECT ON sender.vw_sender TO kunigo;

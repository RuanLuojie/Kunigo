-- 寄件服務：讓寄信程式和服務設定拿到每一個寄件服務，密碼或權杖解開，照試的先後排
CREATE VIEW sender.vw_sender WITH (security_invoker = true) AS
SELECT s.id,
       s.type,
       s.position,
       s.name,
       s.host,
       s.port,
       s.username,
       public.pgp_sym_decrypt(CASE WHEN s.type = 'resend' THEN g.secret ELSE s.secret END, current_setting('app.mail_key')) AS secret,
       s.is_active,
       s.created_at,
       s.updated_at,
       COALESCE(public.pgp_sym_decrypt(s.secret, current_setting('app.mail_key')), '') <> '' AS has_secret,
       (SELECT max(f.updated_at) FROM sender.sender AS f WHERE f.type IN ('smtp', 'resend')) AS latest_updated_at,
       CASE WHEN s.type <> 'resend' THEN NULL
            WHEN g.id IS NULL THEN 'none'
            WHEN x.refused THEN 'refused'
            ELSE 'on' END AS link,
       CASE WHEN x.refused THEN t.reason END AS link_reason,
       CASE WHEN s.type = 'resend' AND (g.id IS NULL OR x.refused) THEN 'none' WHEN s.is_active THEN 'on' ELSE 'off' END AS state,
       s.is_active AND (s.type = 'smtp' OR COALESCE(NOT x.refused AND g.expires_at > now(), false)) AS usable,
       g.id AS grant_id,
       g.client_id,
       public.pgp_sym_decrypt(g.refresh, current_setting('app.mail_key')) AS refresh,
       g.linked_at,
       g.expires_at,
       COALESCE(NOT x.refused AND g.expires_at < now() + interval '5 minutes' AND t.is_running IS NOT TRUE, false) AS refresh_due,
       COALESCE(t.attempt, 0) + 1 AS attempt
  FROM sender.sender AS s
  LEFT JOIN sender.sender AS g ON g.type = 'grant' AND g.sender_id = s.id
  LEFT JOIN LATERAL (SELECT a.attempt, r.outcome, r.reason, r.created_at AS ended_at, r.id IS NULL AND a.expires_at > now() AS is_running
                       FROM sender.sender AS a
                       LEFT JOIN sender.sender AS r ON r.type = 'result' AND r.sender_id = a.sender_id AND r.attempt = a.attempt
                      WHERE a.type = 'start' AND a.sender_id = g.sender_id
                      ORDER BY a.attempt DESC LIMIT 1) AS t ON true
 CROSS JOIN LATERAL (SELECT COALESCE(t.outcome = 'refused' AND t.ended_at > g.linked_at, false) AS refused) AS x
 WHERE s.type IN ('smtp', 'resend')
 ORDER BY s.position, s.id;

COMMENT ON VIEW sender.vw_sender IS '寄件服務，一個一列；secret 是解開的密碼或寄信用的權杖。';

COMMENT ON COLUMN sender.vw_sender.secret IS '[smtp] 登入 SMTP 的密碼、[resend] 寄信時帶給 Resend 的權杖（連接後才有），解開的原文。';

COMMENT ON COLUMN sender.vw_sender.has_secret IS '[smtp] 密碼設了沒。';

COMMENT ON COLUMN sender.vw_sender.latest_updated_at IS '所有寄件服務裡最後一次修改的時間（每一列一樣）。';

COMMENT ON COLUMN sender.vw_sender.link IS '[resend] 連接的狀態：none＝還沒連接；on＝已連接；refused＝Resend 拒絕換新，要重新連接。SMTP 是空的。';

COMMENT ON COLUMN sender.vw_sender.link_reason IS '[resend] 要重新連接時 Resend 回的原因。';

COMMENT ON COLUMN sender.vw_sender.state IS '寄信時用不用得到：on＝用得到；off＝停用；none＝Resend 未連接、要重新連接。';

COMMENT ON COLUMN sender.vw_sender.usable IS '現在拿得來寄：啟用中，Resend 還要已連接、寄信用的權杖還沒到期。';

COMMENT ON COLUMN sender.vw_sender.grant_id IS '[resend] 它的授權那一列的 id；還沒連接是空的。';

COMMENT ON COLUMN sender.vw_sender.client_id IS '[resend] 連接時跟 Resend 註冊拿到的用戶端代號。';

COMMENT ON COLUMN sender.vw_sender.refresh IS '[resend] 跟 Resend 換新權杖用的那一把，解開的原文。';

COMMENT ON COLUMN sender.vw_sender.linked_at IS '[resend] 管理員最近一次連接的時刻。';

COMMENT ON COLUMN sender.vw_sender.expires_at IS '[resend] 寄信用的權杖到期的時間。';

COMMENT ON COLUMN sender.vw_sender.attempt IS '[resend] 該換新時，這一次是第幾次。';

COMMENT ON COLUMN sender.vw_sender.refresh_due IS '[resend] 該換新了：已連接、寄信用的權杖 5 分鐘內到期、沒有別的程式正在換。';

GRANT SELECT ON sender.vw_sender TO kunigo, mailjob;
